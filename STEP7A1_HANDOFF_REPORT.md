# S-ReadNovel · Bàn giao Phase 1.5 · Step 7A.1

**12/12/2026 · Chờ developer review · 7B NOT STARTED / NOT AUTHORIZED**

Agent tiếp theo đọc [AGENTS.md](AGENTS.md), [PROJECT_STATE.md](PROJECT_STATE.md) và báo cáo này. Công việc tiếp theo là chuẩn bị phương án chia đợt Terraform và tiêu chí duyệt từng đợt ở local. Chưa được gọi AWS, triển khai hoặc thay đổi dữ liệu. Thiếu file khi clone tại SHA dưới đây là điều dự kiến.

## 1. VERIFIED · Bằng chứng kiểm tra lại

- Local `D:/MyProject`, nhánh `feature/aws-migration`. HEAD, ref local `origin/feature/aws-migration` và commit GitHub trả về cho nhánh cùng là [a70bf3d8cf3cdf71ce770c399686c991aca4558f](https://github.com/CaoSangg/Read-Novelll/commit/a70bf3d8cf3cdf71ce770c399686c991aca4558f). Đối chiếu cây Git tại SHA này xác nhận các file nào có trong checkpoint.
- GitHub trả cùng repository ID `1446772454`, tên chuẩn `CaoSangg/Read-Novelll` và default branch `main` cho tên mới lẫn `CaoSangg/KVTD-Read_And_Play`. Developer chủ động đổi tên. **Đã đóng vấn đề danh tính repo** nêu ở báo cáo 7A. Giữ nguyên origin cũ. Còn phải kiểm claim OIDC thật trước khi cấp quyền.
- [FastAPI CI #2](https://github.com/CaoSangg/Read-Novelll/actions/runs/48947070713) cho push tại SHA trên trả SUCCESS cho Python lint and format, Python tests with PostgreSQL, Reader JavaScript tests và Docker ARM64 build and HTTP smoke. PR Quality Gate và Deploy Preview Feature skipped. Đây là kết quả CI của SHA đã commit. Các file local bên dưới chưa được CI đó kiểm tra.
- [CI FastAPI](.github/workflows/ci-python.yaml) build và load image trên runner. [Workflow production](.github/workflows/deploy-production.yaml) vẫn chạy Vercel khi push `main`. Chưa có CD AWS. Không kiểm tra dashboard Vercel hoặc trạng thái dịch vụ production trong đợt này.

### Khác biệt giữa GitHub và local

| File | Checkpoint GitHub | Local trước bàn giao | Sau đồng bộ |
|---|---|---|---|
| `AGENTS.md` | Step 5 NEXT, Step 6 chưa bắt đầu | Đã sửa local từ 7A | Cập nhật mốc 7A.1, điều kiện vào 7B và repo chuẩn. Mục 4–7 khớp HEAD khi chuẩn hóa xuống dòng. |
| `README.md` | Một tiêu đề | Sạch | Bổ sung cách chạy và dừng Compose an toàn, kiến trúc, liên kết bàn giao |
| `.gitignore` | Có quy tắc env, legacy, docs | Sạch | Bổ sung credential, Terraform, inventory, volume và backup ngoài phạm vi `infra/.gitignore` |
| `PROJECT_STATE.md` | Chưa có | Bản developer cung cấp, untracked | Đã đồng bộ, vẫn untracked. Sửa nhầm lẫn trong bản nháp về trạng thái tracked. |
| `STEP7A_INFRA_DESIGN_REPORT.md` | Chưa có | Báo cáo gốc ở root, untracked | Giữ nguyên làm bằng chứng lịch sử |
| `infra/` | Chưa có | 23 file untracked cùng cache ignored | Không thay đổi nguồn |
| `STEP7A1_HANDOFF_REPORT.md` | Chưa có | Chưa có | Tạo mới, untracked |

Index ban đầu trống. **Working tree có thay đổi cần bảo vệ**. Không reset, clean, stage hàng loạt hoặc ghi đè tài liệu của developer. `git diff` bỏ qua file untracked, cần xem thêm `git status --short --untracked-files=all`. Chỉ `docs/phase0.md` đã tracked dù khớp ignore. Đó là lịch sử Vercel. Checklist 10 bước, báo cáo 5/6 trong `docs/` và thư mục `src/`, `supabase/` vẫn ở local, không đưa vào Git.

### Kiểm kê đủ 23 file infra

Tất cả đường dẫn dưới đây tương đối với `infra/`, trạng thái Git **??**. Có thể review để commit source, test, ví dụ và lockfile theo danh sách này.

| Nhóm | File | Nhận xét |
|---|---|---|
| Quy tắc (2) | `.gitattributes`, `.gitignore` | LF cho script/template và quy tắc loại artifact |
| Terraform root (6) | `terraform/.terraform.lock.hcl`, `terraform/versions.tf`, `terraform/variables.tf`, `terraform/compute.tf`, `terraform/iam.tf`, `terraform/storage.tf` | Khóa AWS provider 6.75.0, partial S3 backend, inputs, EC2/EBS, IAM, ECR, backup và Budget |
| Network (3) | `terraform/modules/network/main.tf`, `terraform/modules/network/routes.tf`, `terraform/modules/network/firewall.tf` | VPC, subnet, route, SG, S3 Gateway |
| Test (2) | `terraform/tests/network.tftest.hcl`, `terraform/tests/safety.tftest.hcl` | Provider mock, 5 run dùng command plan |
| Ansible (3) | `ansible/inventory.example.yml`, `ansible/prepare.yml`, `ansible/verify-local.sh` | Inventory mẫu, guard trước facts, kiểm tra local |
| Common và App (4) | `ansible/roles/common/tasks/main.yml`, `ansible/roles/app/tasks/main.yml`, `ansible/roles/app/templates/Caddyfile.j2`, `ansible/roles/app/templates/compose.yml.j2` | User hệ thống, Docker, cấu hình App và Caddy theo digest |
| DB (3) | `ansible/roles/db/tasks/main.yml`, `ansible/roles/db/templates/compose.yml.j2`, `ansible/roles/db/templates/readnovel-db.service.j2` | Bundle offline, kiểm hash và image. Hai template runtime để dành Step 8. |

**Không đưa lên Git** thư mục `infra/terraform/.terraform/` gồm metadata module, license cache và provider executable. Giữ `.terraform.lock.hcl` để tái lập phiên bản. Loại state, plan, tfvars thật, backend config thật, inventory thật, SSH keys, credentials, runtime.env, bundle, dump và volume. Dùng `inventory.local.yml` và lưu bí mật ngoài checkout. Không xuất ARN, account ID thật, IP quản trị hoặc secrets vào bằng chứng. Các ID và IP test là giá trị ví dụ. Owner ID của Canonical trong bộ lọc AMI là định danh nhà phát hành công khai.

Kiểm `git check-ignore -v` với đường dẫn mẫu và `git ls-files --cached --ignored --exclude-standard`. Quét 23 file theo mẫu AWS key, private key, GitHub token và URI PostgreSQL có mật khẩu không thấy kết quả. Đây là kiểm tra theo mẫu. Cần review diff và quét secrets trước commit, đặc biệt tên file không khớp quy tắc ignore.

## 2. Kiểm tra local đợt bàn giao

| Kết quả | Phạm vi |
|---|---|
| PASS | `git diff --check`, 20 liên kết local trong bốn tài liệu bàn giao, đối chiếu mục 4–7 của AGENTS với HEAD. SHA-256 của 23 file nguồn infra và báo cáo 7A gốc không đổi trước và sau đồng bộ. |
| PASS | Terraform fmt -check -recursive, validate và test 5/5 dùng provider đã cache, AWS mock. Không init lại, không plan với AWS thật. |
| PASS | Parse 5 YAML bằng PyYAML, render 4 template Jinja strict với dữ liệu mẫu. Kiểm digest, proxy IP, port DB private, pull policy và guard không tự tạo thư mục bind. |
| PASS | Docker Compose config --quiet cho `docker-compose.local.yml` bằng biến giả, exit 0. Có cảnh báo không đọc được Docker config người dùng trong sandbox. Không khởi động container. |
| BLOCKED | Lần thử syntax-check mới không tìm thấy `/tmp/rn7a-ansible/bin/ansible-playbook` trong WSL. Chưa xác minh lại bằng Ansible thực, Caddy hoặc systemd. |
| SKIP | Không chạy pytest, JS, browser hoặc regression DB cho thay đổi tài liệu. Không gọi AWS, không kiểm tra billing hay runtime EC2. |

### Kiểm tra liên kết sau F01 · 13/12/2026

- **REPORTED** · Lượt trước ghi nhận **20/20 PASS** trong bốn tài liệu ở workspace developer và **19/24 PASS** trên clean checkout khi tính thêm bốn liên kết của `STEP7A_INFRA_DESIGN_REPORT.md`. Năm đích thiếu thuộc `docs/`.
- **VERIFIED** · Đã tái hiện cả hai kết quả trước khi sửa. Sau khi chuyển năm liên kết lịch sử thành tên file inline code, **19/19 PASS** trên cây clean checkout mô phỏng từ HEAD và đúng 29 file dự kiến commit, không dùng file ignored. Bốn tài liệu bàn giao còn 15 liên kết local, báo cáo 7A có 4. Không kiểm tra URL ngoài.
- **PENDING** · Ansible **NOT VERIFIED** trong lượt sửa tài liệu này. Chưa chạy lại Ansible. Step 7B chưa được cấp quyền.

## 3. REPORTED · Bằng chứng lịch sử

- Đã đọc `docs/Checklist_10buoc_phase1.5_FASTAPI.md`, `docs/STEP5_DOCKER_REPORT.md`, `docs/STEP6_CICD_REPORT.md` và `STEP7A_INFRA_DESIGN_REPORT.md`. Giữ nguyên các mốc pending trong báo cáo cũ. Developer đã nghiệm thu 1–6 sau đó. Báo cáo 5/6 ghi 425 Python và 111 JavaScript PASS local, ARM64 qua giả lập. Không dùng số này làm kết quả mới hoặc bằng chứng EC2.
- Agent 7A báo cáo Terraform init backend tắt, Ansible core 2.19.5 qua syntax và guard, Compose render PASS, Caddy adapt có cảnh báo. Systemd chỉ qua cú pháp khi bỏ kiểm tra dependency đầy đủ. Chưa có bằng chứng boot thật, TLS hay restore.
- Theo báo cáo 7A và bản handoff developer, role Academy gọi STS được nhưng `ec2:DescribeVpcs` ở `us-east-1` bị explicit deny. Không thử vượt quyền. Agent 7A ghi nhận không tạo tài nguyên. Chưa có inventory độc lập chứng minh account trống.

## 4. APPROVED · Quyết định developer

Đã nghiệm thu Steps 1–6. CD mới có thiết kế. Step 7A DESIGN READY. Đích cuối là hai EC2 Graviton ARM64, Terraform, Ansible, Docker Compose, FastAPI/Jinja2/JS, Caddy HTTPS, PostgreSQL 16 + pgvector, EBS gp3 và S3. ECR Private cùng GitHub OIDC. Loại K3s, Kubernetes, EKS và Harbor. Ưu tiên account cá nhân. Chạy thật ngắn hạn, lưu bằng chứng demo/CV, sau đó có thể dừng hay thu hồi an toàn. Giữ nguyên Vercel/Supabase, DNS và main đến khi duyệt cutover.

## 5. PENDING · Thứ tự phê duyệt và tiêu chí dừng

**7A.1 còn việc local.** Chưa duyệt triển khai. Tách những việc có thể làm ngay trên tài liệu khỏi các thao tác cần quyền mới.

1. **Rà soát Terraform.** Một root hiện khai báo cả mạng, IAM, storage, EC2 và EIP. Budget mặc định tắt khi thiếu email, publisher mặc định tắt. Chưa thể chạy riêng đợt Budget an toàn từ root này. Đề xuất tách bootstrap state/Budget, foundation và compute thành root độc lập hoặc revision nhỏ có review. Foundation giữ cùng nhau role DB, bucket và endpoint do policy tham chiếu chéo. Chỉ truyền subnet, SG, profile và AZ cần thiết cho compute. Không dùng `-target` thường xuyên thay cho phân đợt.
2. **Lập test bổ sung.** Kiểm mỗi đợt không sinh tài nguyên đợt sau, phủ định quyền publish của App và quyền xóa backup của DB, đúng subject/region, không có NAT, chi phí theo giờ và ngưỡng cảnh báo. Test hiện có chưa chứng minh mọi quyền IAM, chi phí hay phân tách đợt. Chưa refactor hoặc thêm test IaC trong đợt đồng bộ tài liệu.
3. **Chuẩn bị vận hành.** S3 Gateway không tải gói Ubuntu hoặc image ECR cho DB. Cần kiểm chữ ký manifest trên controller, tập dependency đúng Noble ARM64, thử sai hash và mất Internet, quy trình vá OS qua ProxyJump. App role chỉ stage cấu hình, chưa cung cấp secret, CA, pull hay deploy thật. Bảo vệ digest đang chạy và rollback trước khi ECR lifecycle dọn image. OIDC cần kiểm aud, sub thật, branch và environment bảo vệ, reviewer và quyền tối thiểu. Không mở SSH công khai cho runner.

| Đợt chưa được cấp quyền | Bằng chứng cần có và điểm dừng |
|---|---|
| 7B.0 · chỉ đọc | Developer duyệt 7A.1 và cho phép kiểm tra account cá nhân cụ thể. Kiểm STS, role, Region/AZ, quyền, quota, AMI, key pair, inventory, CIDR và tên trùng, EIP, S3, IAM/OIDC, ECR, credits, Billing và Budgets. Ghi bằng chứng đã che thông tin. Dừng nếu sai account, thiếu quyền hoặc chưa xác định chi phí. |
| 7B.1 · state và chi phí | Duyệt riêng dự toán, số giờ demo, ngày dừng, phần tài nguyên còn tính phí, người nhận cảnh báo, kế hoạch rollback và plan bootstrap. Backend S3 riêng, mã hóa, versioning, block public, lock và phục hồi. Ngân sách 55 USD, cảnh báo 44 USD không phải trần cứng. |
| 7B.2 · foundation | Chỉ sau review plan riêng. Xác nhận không có compute hoặc delete/replace ngoài dự kiến. Kiểm IAM/PassRole, VPC, SG, endpoint, S3 và ECR. Nếu lỗi, dừng, bảo toàn state và đối chiếu resource ID trước khi sửa. |
| 7B.3–4 · compute và bootstrap | Duyệt phí và plan từng đợt. Kiểm ARM64, IMDSv2, SG, ProxyJump, EIP App, DB private và attachment mã hóa đúng AZ. Thử bootstrap offline trên lab được duyệt. Không format, mount, init PostgreSQL hay migrate. 7B không cấp quyền CD hoặc cutover. |
| 8–10 · duyệt riêng | Step 8 kiểm UUID, mất mount, backup và restore. Step 9 diễn tập DB cô lập. Step 10 kiểm deploy, health, Reader, rollback, snapshot và bảo toàn phần dữ liệu phát sinh trước mọi quyết định DNS, merge hay thay Vercel. |

**Chi phí chưa chốt.** Ước tính 7A cho 730h và 80h mỗi máy lần lượt là 46,72 và 19,16 USD tại Singapore, 38,48 và 16,64 USD tại N. Virginia. Chưa chọn Region. Tính lại chi phí thực tế theo account, không mặc định credits. Stop EC2 vẫn có thể phát sinh phí EBS, EIP, backup, ECR, snapshot và monitoring.

**Bằng chứng bàn giao sau demo.** Lưu SHA, digest, kết quả kiểm thử, ảnh HTTPS, restore và rollback đã che thông tin. Ghi inventory theo owner và ngày hết hạn, xác nhận bản sao có thể khôi phục, dừng App trước DB. Duyệt riêng việc giải phóng tài nguyên, giữ đường tái triển khai, kiểm hóa đơn sau cập nhật. Không tự xóa state, volume hoặc dữ liệu.

## 6. Developer review trước commit

- Đợt tài liệu gồm `AGENTS.md`, `PROJECT_STATE.md`, `README.md`, `STEP7A1_HANDOFF_REPORT.md` và `.gitignore`. Review cả diff tracked và nội dung file mới.
- Đợt 7A gồm 23 file trong bảng và báo cáo gốc `STEP7A_INFRA_DESIGN_REPORT.md` nếu đã duyệt công bố. Báo cáo gốc còn nhận định cũ về tên repo. Giữ mốc lịch sử, đọc cùng phần xác minh tại đây.
- Chỉ chọn file đã duyệt. Kiểm lại danh sách staged, diff, secrets và CI trên SHA mới sau khi developer tự push. Không dùng `git add .`. Không có commit, push, PR hoặc merge từ Agent.
