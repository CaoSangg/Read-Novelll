# S-ReadNovel · Phase 1.5 · Thiết kế hạ tầng Step 7A

**12/12/2026 · Chỉ thiết kế và kiểm tra local. Dừng trước 7B.**

Có thể review thiết kế Phương án B + ECR. Chưa đủ bằng chứng để cấp tài nguyên. Role tạm trả explicit deny khi đọc VPC. Git remote và repo chạy CI khác tên. Singapore dự kiến 46,72 USD/tháng, cao hơn ngưỡng cảnh báo 44 USD. Cần chốt cả ba điểm trước khi triển khai.

## 1. Baseline và nguồn quyết định

- Checkout `D:/MyProject`, nhánh `feature/aws-migration`, HEAD `a70bf3d8cf3cdf71ce770c399686c991aca4558f`. Ban đầu cả index và working tree sạch.
- Developer nghiệm thu Steps 1–6. Git ghi nhận `1ab1c53` (Reader), `9f09868` (Docker), `1203cab` (CI) và `a70bf3d8` (bỏ phụ thuộc test vào Next.js). Qua GitHub, [FastAPI CI #2](https://github.com/CaoSangg/Read-Novelll/actions/runs/48947070713) cho push SHA trên có bốn job success gồm Ruff, Python/PostgreSQL, Reader JS và Docker ARM64 HTTP smoke. Hai workflow legacy Preview và PR skipped. Không suy ra trạng thái Vercel từ kết quả này.
- Local `origin` là `CaoSangg/KVTD-Read_And_Play`. GitHub trả đúng run cho `CaoSangg/Read-Novelll`, truy vấn theo tên remote không trả run cùng SHA. Chưa rõ redirect hay đổi tên. Giữ nguyên remote. Xác minh repository ID, owner ID, tên chuẩn, ref, default branch và claim thực tế trước khi bật OIDC hoặc push.
- Đã đối chiếu `AGENTS.md`, checklist 10 bước, `PLAN3.1.md`, báo cáo Step 5/6 trong `docs/` local với Dockerfile, Compose, CI, settings, lifespan, proxy auth và DB. Báo cáo cũ ghi pending tại thời điểm viết. Kết quả push trên và xác nhận của developer cập nhật mốc nghiệm thu. Giữ nguyên chính sách opaque session và tách Guest/Auth. K3s, Harbor, Kubernetes và EKS ngoài Phase 1.5.
- Dockerfile Python 3.12, `appuser`, 1 worker, `--no-proxy-headers`, liveness HTTP. Pool mặc định 1–5. Production cần DB khi startup. Compose local có dev seed và marker riêng. Tuyệt đối không tái dùng `db/compose-init/00-bootstrap.sql` cho production. Bước 8 duyệt migrations 001–004, `uuid-ossp`, `pgcrypto`, `pg_trgm`, `vector` và role ứng dụng riêng. Không đổi DB hoặc workflow.

## 2. Mạng và đường quản trị

~~~text
Internet IPv4 80,443                       Admin IPv4 /32 TCP 22
           |                                        |
           +---------------- IGW -------------------+
                              |
VPC 10.0.0.0/16           1 EIP đề xuất                 cùng AZ
  public 10.0.1.0/24     [sg-app | EC2 App | Caddy -> FastAPI:8000]
  local + default IGW          | private IP TCP 5432 và ProxyJump 22
  private 10.0.2.0/24    [sg-db  | EC2 DB  | PostgreSQL 16 + pgvector]
  local + prefix S3            |                    + gp3 50 GiB
                               +-- TLS 443 -> S3 Gateway -> bucket/postgres/
~~~

Hai /24 rời nhau trong /16. Hai bảng route gắn tường minh. Chỉ App có `0.0.0.0/0` tới IGW. Không tự cấp IP public ở subnet hoặc EC2. Một EIP riêng cho App giúp ổn định địa chỉ qua stop/start, phải duyệt phí. Không bật IPv6. Một AZ tránh phí liên AZ và giữ volume cùng AZ với DB. Mất AZ hoặc một host sẽ gián đoạn dịch vụ. Không cam kết HA.

| Luồng | Quy tắc |
|---|---|
| Internet → App | TCP 80/443. Chỉ Caddy publish port. Không publish 8000. Trước cutover, [Caddy](https://caddyserver.com/docs/caddyfile/matchers) giới hạn client /32 và trả 403 cho nguồn khác. Dùng tên thử nghiệm được duyệt, giữ DNS production. |
| Admin → App → DB | TCP 22 từ IP cố định /32 tới App. App egress và DB ingress tham chiếu SG đối diện trên 22. SSH config riêng trên controller đặt `Host rn-jump` với EIP, user ubuntu, key App, IdentitiesOnly, StrictHostKeyChecking và ForwardAgent no. DB dùng key khác lưu trên controller. Kiểm fingerprint cả hai qua kênh độc lập. Giới hạn PermitOpen tới DB:22 trên jump. |
| App → DB | TCP 5432 qua IP private với SG hai chiều khớp. Không tham chiếu CIDR public. DB Step 8 yêu cầu TLS verify-full, SAN đúng host, pg_hba giới hạn App và SCRAM. SG cho phép mọi process trên App dùng đường này, nên vẫn cần xác thực riêng. |
| Egress | App TCP 80/443 để cập nhật, ECR, ACME và hai port nội bộ trên. DB chỉ 443 tới prefix list S3 regional. SG stateful. AmazonProvidedDNS, IMDS và Amazon Time Sync là dịch vụ link-local cần kiểm riêng. Không suy ra DNS bị lọc bởi SG. |

Kiểm tra 7B phải so VPC với VPC hiện có, peering, VPN, LAN và subnet Docker `172.30.71.0/24`. Đối chiếu AZ ID, quota, tính sẵn có t4g, NACL và ephemeral return traffic. Chỉ gắn sg-app cho App. Kiểm tra route hiệu lực, SG và kết nối cho phép/từ chối trên chính lab được duyệt. Không có kết quả kiểm tra mạng thật trong 7A.

## 3. Terraform và state

[Root](infra/terraform) dùng Terraform >=1.10 và <2, AWS ~>6.0 khóa 6.75.0. [Module network](infra/terraform/modules/network) dùng AWS >=6 và <7. Module local theo cùng Git SHA. Root tách file theo vòng đời, tránh thêm module registry.

| Thành phần | Dự kiến tạo theo cấu hình |
|---|---|
| network | 1 VPC, 2 subnet, 1 IGW, 2 route table, 2 association, 1 default route, 1 S3 Gateway, 2 SG và 10 rule riêng |
| compute | 2 EC2 t4g.small, 2 root gp3 20 GiB mã hóa, 1 EIP, 1 gp3 50 GiB mã hóa và attachment riêng. IMDSv2 bắt buộc, hop limit 1, termination protection. |
| storage | 1 ECR Private AES256 immutable, lifecycle, scan on push. 1 bucket backup SSE-S3, versioning, block public cả 4, TLS-only, retention. Budget account tùy chọn qua `budget_email`. |
| iam | 2 role EC2, 2 instance profile, 2 policy nội tuyến. Publisher thêm 1 role và policy khi bật, lookup OIDC provider có sẵn. Thiếu provider cần bootstrap được duyệt riêng. |

Bắt buộc nhập account ID (provider allowlist), environment lab/production, region, AZ, AMI ID, admin_ip và hai key pair names đã có. Không tạo private key. Lọc [Canonical](https://documentation.ubuntu.com/_/downloads/aws/en/latest/pdf/) owner 099720109477, Noble 24.04 arm64 server gp3, trạng thái available. Xác minh ID, bản vá và kiến trúc trước khi duyệt. Tags Project, Environment, Owner, Phase, ManagedBy và Name/Role cho tài nguyên chính. Kiểm tra tags thực tế trên volume gốc khi xem plan.

**State** · [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3) partial với encrypt và use_lockfile. Chưa có backend. Bootstrap độc lập bucket state ngoài bucket backup, versioning, SSE-S3 hoặc KMS đã duyệt chi phí, TLS-only, block public, retention version và kiểm thử phục hồi. Tách key theo account/region/environment, truyền cấu hình bằng file ngoài Git. Role tạm chỉ ListBucket theo prefix, Get/Put đúng key state, Get/Put/Delete riêng `.tflock`. Không Delete state. Không ghi credentials trong backend, tfvars, plan, console hay CI artifact. Khóa và mã hóa plan lưu ngắn hạn. Giữ `.terraform.lock.hcl` trong Git.

**Bảo vệ** · prevent_destroy cho cả host, data disk, attachment và bucket. Không force detach hay force delete, yêu cầu final snapshot cho volume. Guard của Terraform mất hiệu lực nếu xóa block khỏi source. Bắt buộc review mọi delete/replace, hạn chế IAM xóa volume/snapshot/bucket, kiểm DeleteOnTermination=false trên data disk. Root có thể mất khi thay host. Dữ liệu bền chỉ trên data EBS và backup. Không coi snapshot cuối là bản backup định kỳ.

## 4. Ansible và bootstrap không NAT

[prepare.yml](infra/ansible/prepare.yml) mặc định chặn trước khi thu facts. Ví dụ inventory dùng IP tài liệu. Chỉ sau duyệt 7B mới dùng inventory riêng và biến boolean `step7b_approved`. Đây là guard thao tác, không thay thế IAM. Controller Linux, SSH host key đã pin, ubuntu có Python 3 và sudo. Không lưu khóa hay runtime.env trong repo.

- **common** tạo user hệ thống không login, không thuộc docker group và thư mục cấu hình root 0700. App chạy bằng user trong image, không cấp socket Docker cho container.
- **app** dùng gói Ubuntu `docker.io` và `docker-compose-v2`. Stage Caddyfile và compose 0600. Biến `public_host`, `admin_ip`, `ecr_registry`, `release_env`, `app_digest`, `caddy_digest` phải khớp review. Caddy chỉ tin kết nối trực tiếp, thay X-Forwarded-For bằng peer. FastAPI chỉ tin IP Caddy cố định. Kiểm host, origin HTTPS, CSRF, Secure cookie và IP rate limiter. File `/etc/readnovel/runtime.env` root 0600 cấp ngoài Terraform với SECRET_KEY ngẫu nhiên và DATABASE_URL TLS. Bổ sung CA bind và quản lý secret trước runtime. Không để log hoặc docker inspect lộ biến. Docker restart unless-stopped, Caddy đợi liveness, chứng chỉ ở volume riêng. Readiness là gate phát hành riêng.
- **db** chỉ stage bootstrap, load image, chuẩn bị mount point trống. Không cài unit, tạo PGDATA, mount, format, chạy container DB hay seed. [Template systemd](infra/ansible/roles/db/templates/readnovel-db.service.j2) và Compose DB là bản chuẩn bị Step 8 cho cluster đã tồn tại. Chưa phải cấu hình PostgreSQL production.

### Phương án chọn · chuyển offline qua SSH ProxyJump

1. Lấy danh sách gói và version của DB mục tiêu. Dùng máy build ARM64 sạch cùng Noble, AMI và trạng thái gói tương đương. Xác minh chữ ký InRelease Ubuntu, hash package và hạn metadata. Tải đủ dependency docker.io, docker-compose-v2, ca-certificates, công cụ NVMe, client S3 chạy trên host, các bản vá và kernel cần thiết. Không dựa vào cache gói đã cài trên App. Kiểm offline trên bản sao disposable mất Internet trước khi chuyển.
2. Resolve pgvector/pgvector PostgreSQL 16 theo digest manifest linux/arm64 đã review. Kiểm signature/provenance nếu có, scan và đối chiếu nguồn. Lưu manifest digest, config ID, version PG và extension. Tag local `readnovel-postgres:offline` rồi docker save thành `postgres.tar`. Đóng tar gồm `deb/*.deb` và `postgres.tar`. Người duyệt ký manifest SHA-256 toàn tar và image ID. Controller xác minh chữ ký bằng public key tin cậy độc lập, kiểm danh sách path không tuyệt đối, symlink hoặc traversal. Truyền `offline_bundle`, `bundle_sha256` và `postgres_image_id` từ manifest đã duyệt. Checksum tự cấp cùng file không chứng minh nguồn.
3. Ansible copy qua ProxyJump, đối chiếu SHA-256 trước unarchive, APT local --no-download --no-remove, docker load, inspect OS, kiến trúc và config ID. Compose pull_policy never. Dừng nếu thiếu gói, sai hash, sai ID, sai kiến trúc hoặc thiếu dung lượng. Không mở Internet để chữa lỗi. Kiểm dung lượng root cho tar, bản giải nén và layer. Dọn cache bootstrap sau nghiệm thu theo phê duyệt.
4. Hàng tuần và ngay khi có CVE nghiêm trọng, tạo lại bundle từ inventory hiện hành. Duyệt diff, snapshot trước thay đổi, thử offline và reboot trên lab, lên lịch maintenance, xác minh kernel, Docker và mount sau reboot. Không dựa vào unattended upgrades Internet trên DB. Nếu lỗi giữ DB dừng, phục hồi root đã duyệt và gắn lại đúng data sau kiểm tra. Không nâng major PostgreSQL theo quy trình vá OS.

[S3 Gateway](https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints-s3.html) không có phí endpoint, chỉ phục vụ S3 cùng vùng. [ECR PrivateLink](https://docs.aws.amazon.com/AmazonECR/latest/userguide/vpc-endpoints.html) cần ecr.api, ecr.dkr và access S3 layer riêng. Policy hiện tại chỉ cho backup nên không tải layer. Hai [interface endpoint](https://aws.amazon.com/privatelink/pricing/) một AZ thêm 18,98 USD/tháng Singapore hoặc 14,60 Virginia, cộng data và vẫn thiếu APT. [NAT công cộng](https://aws.amazon.com/vpc/pricing/) ở [Singapore](https://natiffy.com/nat-gateway-pricing/) khoảng 43,07 USD/730 giờ cộng 0,059/GB, IPv4 và transfer. NAT mở thêm egress. Offline tránh phí cố định đó nhưng đòi công duy trì chuỗi cung ứng và lịch vá.

## 5. Mount safety, backup và restore · Bước 8

- Đối chiếu volume ID với NVMe serial, AZ, kích thước, filesystem UUID duy nhất và trạng thái dữ liệu. Tên `/dev/sdf` trong API không đảm bảo là tên Linux. Dừng nếu mơ hồ, mất chữ ký filesystem hoặc thấy disk lạ. Ghi UUID đã xác nhận vào fstab và sentinel `.ebs_mounted_ok` trên EBS sau quy trình khởi tạo riêng. Không tự format khi mount thất bại.
- systemd RequiresMountsFor, BindsTo mount unit, kiểm mountpoint, UUID, sentinel, PG_VERSION=16 và image ID trước compose. DB restart=no, pull never, bind create_host_path=false. Step 8 bổ sung kiểm source PGDATA cùng filesystem, cấm symlink, TLS/CA, owner, quyền và tài nguyên. Thử reboot, thiếu EBS, sai UUID, mất sentinel, image khác, Docker restart và mất mount khi chạy trên bản sao. Kỳ vọng fail closed và không sinh dữ liệu ở root.
- Đề xuất backup logic nightly bằng pg_dump custom format qua tài khoản hạn chế. Lưu globals cần thiết theo quy trình riêng, loại mật khẩu. Host dùng IMDSv2 với region chỉ định, không gọi STS/SSM qua Internet. Upload S3 key duy nhất `postgres/YYYY/MM/DD/<id>`, kèm checksum, version, schema và manifest. Lưu key/version ID ở sổ vận hành ngoài DB để tải theo key chính xác. Kiểm tải lại và hash. Cảnh báo backup quá 24 giờ qua phép kiểm độc lập được duyệt. Mục tiêu đề xuất RPO 24h, chưa đo RTO. Snapshot EBS nhất quán trước thay đổi, giữ hai điểm gần nhất theo dung lượng thực.
- [S3 lifecycle](https://docs.aws.amazon.com/AmazonS3/latest/userguide/lifecycle-expire-general-considerations.html) 30 ngày current, 7 ngày noncurrent, hủy multipart dở sau 1 ngày. Versioning không thay thế Object Lock. Theo dõi marker, version cũ và tăng trưởng. Mỗi tháng diễn tập restore vào cluster cô lập rỗng của môi trường thử, đúng PG16 và extensions. Kiểm SHA-256, pg_restore dừng khi lỗi, row count, FK, nội dung, tài khoản, Resume/Completion/Bookmark và readiness. Nếu mất host, dựng lại host và đường S3 với role/endpoint đã xác minh. Nếu endpoint đổi, cập nhật điều kiện bằng review riêng. Không restore đè production.

## 6. IAM, OIDC và CD có kiểm soát

| Danh tính | Biên quyền |
|---|---|
| Terraform operator | Role ngắn hạn riêng, giới hạn account, region, tag và PassRole đúng hai role EC2 cho ec2.amazonaws.com. Kiểm SCP, permission boundary, quota và quyền tạo IAM trước 7B. Không dùng publisher làm provisioner. |
| GitHub publish | Mặc định tắt. [OIDC](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws) provider có sẵn. StringEquals aud=sts.amazonaws.com, sub=`repo:CaoSangg/Read-Novelll:environment:publish-lab` hoặc publish-production theo environment. Chỉ upload/đọc metadata và findings trên đúng repo ECR. Không deployment, IAM hoặc xóa image. |
| App host | BatchCheckLayerAvailability, BatchGetImage, GetDownloadUrlForLayer đúng ARN repo. [GetAuthorizationToken](https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonelasticcontainerregistry.html) cho App và publisher bắt buộc Resource * vì không có resource type. Giới hạn RequestedRegion. |
| DB host | GetObject, GetObjectVersion, PutObject và AbortMultipartUpload chỉ prefix postgres/ với SourceVpce. Không List, Delete hay ECR. Policy S3 Gateway ràng buộc PrincipalArn role DB. Bucket dùng deny s3:* cho HTTP, không cấp quyền wildcard. |

1. Giữ nguyên CI hiện tại. Chỉ sau review riêng mới thiết kế workflow_dispatch độc lập trên default branch được duyệt. Kiểm repo ID, SHA đầy đủ, trạng thái 4 job đúng SHA. Chỉ cho ref `feature/aws-migration` qua environment deployment branches, chặn tag, fork, PR và main. Với environment, sub không tự kiểm tra branch. Đối chiếu subject thực tế kể cả định dạng immutable hoặc tùy chỉnh. Không nới wildcard khi sai. Cần reviewer độc lập, chặn self-review, tách publish và deploy, khóa concurrency, pin action bằng SHA. Nếu plan GitHub hoặc lab thiếu tính năng thì dừng.
2. Job publish mới cấp id-token write, contents read và chỉ quyền đọc CI cần thiết. Build linux/arm64 từ SHA được duyệt, smoke lại artifact sẽ push vì CI chỉ load local. Push tag immutable `sha-<full SHA>`. Ghi digest, provenance, kết quả [Basic scanning](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-scanning-basic.html) OS và kiểm dependency riêng. Xác minh registry không bật Enhanced ngoài dự toán. Chặn findings nghiêm trọng chưa duyệt. [Lifecycle](https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html) giữ 10 SHA mới và dọn untagged sau 7 ngày. Trước push preview policy, chặn nếu digest đang chạy hoặc rollback có thể bị expire. Không ghi đè tag.
3. Đợt đầu chọn operator qua Ansible SSH đã giới hạn. Không mở SSH cho GitHub runner. Nếu tự động hóa sau này cần role deploy riêng qua kênh được duyệt. App host cài AWS CLI ARM64 đã kiểm chữ ký hoặc credential helper. Dùng [ECR login](https://docs.aws.amazon.com/AmazonECR/latest/userguide/registry_auth.html) qua stdin và DOCKER_CONFIG tạm 0700. Không log token. Pull App bằng URI repo kèm digest và Caddy bằng digest tin cậy. Kiểm kiến trúc và RepoDigests trước khi dùng compose. Không build tại host.
4. Duyệt backup, schema tương thích hai bản, secrets và CA trước rollout. Ghi digest và cấu hình tốt trước đó. Một worker, một replica, có thể gián đoạn ngắn. Trong 60 giây cần 200 cho `/api/health` và `/api/health/readiness` cả nội bộ lẫn HTTPS từ IP được phép. Xác minh trang chủ, tài sản, CSRF, forwarded IP, không ghi dữ liệu nghiệp vụ. Nếu lỗi quay về digest và cấu hình cũ, smoke lại, ghi deployment failed. Nếu cả hai thất bại dừng và điều tra DB. Không rollback schema hay DNS tự động.

## 7. Dự toán USD và năng lực

Đọc [AWS Pricing Calculator](https://calculator.aws/#/createCalculator/ec2-enhancement) và dữ liệu USD calculator ngày 12/12/2026. Đối chiếu [Linux On-Demand Singapore](https://calculator.aws/pricing/2.0/meteredUnitMaps/ec2/USD/current/ec2-calc/Asia%20Pacific%20(Singapore)/OnDemand/Shared/Linux/NA/No%20License%20required/Yes/index.json) và [N. Virginia](https://calculator.aws/pricing/2.0/meteredUnitMaps/ec2/USD/current/ec2-calc/US%20East%20(N.%20Virginia)/OnDemand/Shared/Linux/NA/No%20License%20required/Yes/index.json) bản 11/12. Dùng bảng giá này tính các kịch bản bên dưới. Không lưu hay chia sẻ estimate trên AWS. Chưa có báo giá theo hợp đồng, thuế, tỷ giá hay phí support. Không trừ credits, trial, Free Tier hay phần transfer miễn phí.

| Hạng mục mỗi tháng | ap-southeast-1 | us-east-1 |
|---|---:|---:|
| [EC2](https://aws.amazon.com/ec2/pricing/on-demand/) 2 × 730h × 0,0212 / 0,0168 | 30,952 | 24,528 |
| [gp3](https://calculator.aws/pricing/2.0/meteredUnitMaps/ec2/USD/current/ebs-calculator.json) 2 root × 20 GiB × 0,096 / 0,080 | 3,84 | 3,20 |
| Data gp3 50 GiB, mặc định 3000 IOPS và 125 MiB/s | 4,80 | 4,00 |
| [Public IPv4](https://aws.amazon.com/vpc/pricing/) 1 × 730 × 0,005 kể cả khi stop | 3,65 | 3,65 |
| [ECR](https://aws.amazon.com/ecr/pricing/) 1 GB × 0,10 và Basic scan, không Inspector | 0,10 | 0,10 |
| [S3 Standard SG](https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonS3/current/ap-southeast-1/index.json) / [US](https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonS3/current/us-east-1/index.json) 1 GB/ngày × 37 ngày, gồm noncurrent | 0,925 | 0,851 |
| 1000 PUT và 1000 GET, lần lượt 0,005 và 0,0004 mỗi nghìn | 0,0054 | 0,0054 |
| [EBS snapshot](https://aws.amazon.com/ebs/pricing/) dự phòng 20 GB block tính phí × 0,05 | 1,00 | 1,00 |
| [Internet egress](https://calculator.aws/pricing/2.0/meteredUnitMaps/datatransfer/USD/current/datatransfer-calc.json) 10 GB billable × 0,12 / 0,09 | 1,20 | 0,90 |
| S3 gateway, cùng AZ private, pull ECR và S3 cùng vùng, không NAT/PrivateLink | 0 | 0 |
| [CloudWatch](https://aws.amazon.com/cloudwatch/pricing/) basic EC2, không detailed, custom metrics, log ingestion hay alarm trả phí | 0 | 0 |
| Dự phòng state S3 nhỏ và request phụ, không KMS key riêng | 0,25 | 0,25 |
| **24/7, 730 giờ** | **46,72** | **38,48** |
| **Chạy 20 phiên × 4h mỗi máy, giữ toàn bộ storage, EIP và mức traffic trên** | **19,16** | **16,64** |
| **Tháng 744 giờ, gồm EIP 744h** | **47,39** | **39,02** |

- Không trả trước với On-Demand. Riêng bootstrap 4h ngoài giờ đã tính cho cả hai máy thêm khoảng 0,17 / 0,13 USD nếu giữ EIP sẵn. Inbound bundle không tính thêm. Restore thử tạm cấp thêm 50 GiB trong 24h sẽ thêm khoảng 0,16 / 0,13 USD, chưa gồm máy chạy và truyền dữ liệu. Các ví dụ này chưa được phép thực hiện.
- Chi phí tăng nếu có DNS hosted zone, tên miền, cross-region, log, Inspector, custom KMS, snapshot giữ lâu, version cũ, traffic tăng hoặc lab khác dùng chung account. Tăng thêm 100 GB egress, 37 GB S3 và 30 GB snapshot đưa Singapore lên **61,15 USD**. Giảm 60 GB egress bằng cache và nén sẽ còn khoảng 53,95 USD trước thuế. Nếu không đạt, giảm giờ chạy lab hoặc trình duyệt lại ngân sách trước khi chạy. Không tự rút retention hoặc đổi kiến trúc.
- [AWS Budgets](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html) tùy chọn theo tài khoản, ACTUAL >80% của 55 USD, tức trên 44 USD. Có độ trễ và không dừng tài nguyên. Singapore dự kiến chạm cảnh báo mỗi tháng. Nếu lab không cho tạo Budget, cần developer chấp nhận quy trình theo dõi chi phí và cảnh báo thay thế trước provision.
- Singapore là ứng viên đầu cho người đọc Việt Nam do vị trí, chưa đo RTT. Cả hai profile local cấu hình us-east-1. Virginia rẻ hơn khoảng 8,24 USD/tháng. Chưa xác nhận region nào được phép. So RTT/p95 từ Việt Nam và kiểm lab trước khi chọn.
- [T4g.small](https://aws.amazon.com/ec2/instance-types/t4/) mỗi máy 2 vCPU và 2 GiB RAM, [burstable](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/burstable-credits-baseline-concepts.html). Chọn Standard để hạn chế phí surplus, có nguy cơ throttling khi cạn credit. Đo CPUCreditBalance, RAM/OOM, EBS latency, dung lượng, pool wait, p95 đọc chương và chi phí lúc Argon2, pgvector, backup cạnh tranh tài nguyên. Thử lab riêng với tải đại diện và backup đồng thời. Nếu không đạt, trình phương án sizing mới. Chưa xác nhận đủ năng lực.

## 8. Bằng chứng kiểm thử và tiêu chí nghiệm thu

| Hạng mục | Kết quả | Giới hạn |
|---|---|---|
| Baseline Steps 1–6, CI #2 | PASS | Xác nhận GitHub cho đúng SHA. Chưa giải quyết khác biệt origin. |
| Terraform 1.17.0 Windows amd64 | PASS | fmt -check -recursive, init -backend=false, validate, provider 6.75.0 chữ ký HashiCorp. Không kết nối backend. |
| Test IaC | PASS | 5/5 dùng mock_provider và command=plan. Kiểm CIDR, SG, cổng, IMDSv2, mã hóa, EIP, EBS, immutable, tùy chọn OIDC/Budget, từ chối admin CIDR mở và AZ sai vùng. Chưa xác minh AWS plan. |
| Ansible core 2.19.5 WSL Ubuntu | PASS | syntax-check, list-tasks, check-mode từ chối khi chưa duyệt, Jinja strict, Compose config và assertions, systemd-analyze verify syntax. Có warning thư viện cryptography về DSA. Không dùng key DSA. |
| Caddy và systemd | PASS cú pháp / PENDING runtime | Caddy adapt 2.6.2 Ubuntu amd64 với giá trị mẫu, warning định dạng và header XFF trùng mặc định. Giữ explicit để review. Verify systemd đầy đủ trên WSL thiếu docker.service, chỉ xác nhận cú pháp với --recursive-errors=no. Chưa xác minh systemd boot, TLS và ARM64 trên EC2. |
| Git và phạm vi | PASS | git diff --check, kiểm ignore state, tfvars, plan, backend, provider và inventory local. Không sửa app, DB, workflows hay file .env. Không chạy lại regression ứng dụng vì chỉ thay docs và IaC. |
| Scanner độc lập | SKIP | Không tìm thấy Checkov, Trivy, tfsec hoặc TFLint trong các môi trường đã kiểm. Dùng test IaC và review policy cục bộ. Bổ sung scanner trước plan thật. |
| AWS identity và inventory | FAIL quyền đọc / PENDING xác nhận đích | Default thiếu credentials. Profile còn lại STS trả assumed-role. DescribeVpcs us-east-1 trả UnauthorizedOperation với explicit deny. Không có kết quả inventory khả dụng cho EC2, EBS, VPC, ECR, instance offerings hai vùng, IAM roles, OIDC hay bucket. Không suy ra tài nguyên trống. Không thử vượt deny. |
| Giá, quyền và triển khai | PENDING | Dự toán có cơ sở giá công khai. Chưa duyệt chi phí, quyền IAM/Budgets, AMI, AZ, state, IP admin, backup, runtime, OIDC hoặc CD. |

Kiểm lại tại root, chỉ dùng backend tắt và AWS mock. Ansible chạy từ Linux có ansible-core, Jinja2, PyYAML, Docker Compose v2 và systemd-analyze. Không cần AWS credentials để chạy các kiểm tra này.

~~~sh
terraform -chdir=infra/terraform fmt -check -recursive
terraform -chdir=infra/terraform init -backend=false -input=false -lockfile=readonly
terraform -chdir=infra/terraform validate
terraform -chdir=infra/terraform test
bash infra/ansible/verify-local.sh
~~~

## 9. Kế hoạch 7B · chưa được thực hiện

| Đợt | Bằng chứng bắt buộc trước khi đi tiếp |
|---|---|
| 0 · Xác minh và xin duyệt | Developer xác nhận repo chuẩn, account ID, role và region bằng chứng riêng đã che secrets. Xử lý explicit deny với chủ account. Audit inventory và trùng tên VPC/CIDR, subnet, route, SG, key pair, EIP, profile, role, provider, ECR, bucket, budget, volume, AZ/quota. Duyệt dự toán, quyền tối thiểu, sơ đồ, state, RPO/RTO, cleanup, rollback và không tác động Vercel. Thiếu một mục thì dừng. |
| 1 · Chi phí và state | Chỉ sau phê duyệt 7B rõ ràng. Đặt cảnh báo hoặc quy trình thay thế đã duyệt. Bootstrap backend độc lập, xác minh lock, version và restore thử. Tách input lab khỏi production. Ghi nhận ai được thay đổi resource. |
| 2 · Nền tảng | Xem plan thật đã loại dữ liệu nhạy cảm, đối chiếu danh sách ở mục 3, chi phí và không có delete/replace ngoài duyệt. Tạo mạng, IAM tối thiểu, ECR và S3 trước compute. Kiểm SG, route table, TLS, ownership và policy. Xác minh provider trước khi bật publisher. |
| 3 · Compute | Kiểm AMI và key names. Sau duyệt riêng cho phần phát sinh phí, tạo hai EC2, root, EIP và data EBS. Kiểm IMDSv2, private DB, attachment, encryption, termination protection, ProxyJump, security groups và không public 5432. Không mount hoặc khởi tạo PG. |
| 4 · Bootstrap thử | Thử lại trên lab không có dữ liệu thật, kiểm bundle đúng và sai hash, có đủ dependency khi mất Internet, S3 object thử riêng, tag/digest ARM64 và pull ECR có phê duyệt. Không phát hành ứng dụng. Ghi actual costs, dừng tài nguyên test và đánh giá nghiệm thu Bước 7 riêng. |

Các đợt trên là kế hoạch review. Root hiện mô tả toàn bộ đích, **một lần chạy root có thể tạo cả compute**. Trước 7B tách thay đổi theo đợt bằng revision được review hoặc root/state riêng có hợp đồng output. Không dùng target thường xuyên hay bật cả stack để kiểm thử. Không tạo trùng Budget đã bootstrap. Nếu account giới hạn IAM, trình phương án dùng role có sẵn sau khi rà quyền. Không tự dùng role lab rộng.

**Khi provisioning lỗi** dừng đợt, lưu log đã che bí mật, kiểm lock và version state, đối chiếu state với tài nguyên thực tế theo ID/tag, lập plan sửa nhỏ được duyệt. Không tự retry tạo trùng, ghi đè state, xóa disk hoặc ép detach. Giữ DB cô lập và tắt dịch vụ khi chưa rõ mount. Chỉ rollback thay đổi hạ tầng mới trong phạm vi được duyệt.

**Cleanup lab** lập danh sách owner, TTL, tài nguyên dùng chung và chi phí còn chạy. Dừng compute đúng thứ tự App rồi DB sau shutdown sạch. Stop vẫn tính EIP, EBS, snapshot, S3 và ECR. Đề nghị duyệt riêng việc giải phóng EIP và tài nguyên không dữ liệu theo thứ tự phụ thuộc. Giữ state, audit, backup và data volume cho tới khi xác minh restore và có quyết định riêng. Đối chiếu bill sau khi cập nhật. Không thay Vercel, Supabase, DNS hoặc main.

## 10. Kết luận

- **STEP 7A DESIGN READY** · Sẵn sàng review thiết kế, chưa nghiệm thu vận hành.
- **TERRAFORM VALIDATED LOCAL** · Chỉ local và mock.
- **AWS RESOURCES NOT CREATED** · Không mutation, deployment, thay GitHub Secrets, commit hoặc push.
- **STEP 7B PENDING DEVELOPER APPROVAL** · Step 7 đang thực hiện. Steps 8–10 chưa bắt đầu.
