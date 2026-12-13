# S-ReadNovel · Trạng thái dự án

**12/12/2026 · Phase 1.5 · Mốc hiện tại 7A.1**

Được tiếp tục rà soát và lập kế hoạch local. **7B chưa bắt đầu, chưa được cấp quyền.** Chờ developer duyệt bàn giao và cho phép kiểm tra account đích. Không gọi AWS, chạy Terraform với AWS thật, deploy hoặc thay đổi production trong phạm vi này.

## Bắt đầu từ đây

1. Đọc [AGENTS.md](AGENTS.md) để giữ nguyên quy tắc Reader, Auth, dữ liệu, Git và kiểm thử. Quyết định mới nhất của developer xác định phạm vi. Code và test tại đúng SHA xác định hành vi.
2. Dùng tài liệu này cho trạng thái hiện hành. Xem [bàn giao 7A.1](STEP7A1_HANDOFF_REPORT.md) để đối chiếu từng file, kết quả kiểm tra và điều kiện phê duyệt. Báo cáo cũ phản ánh thời điểm viết.
3. Kiểm tra checkout trước khi làm việc. Bảo toàn cả file chưa commit, file bị ignore và volume. Nếu thiếu bộ nguồn 7A, đối chiếu với developer trước khi dựa vào bản thiết kế hoặc dựng lại file.

~~~powershell
Get-Location
git rev-parse --show-toplevel
git branch --show-current
git rev-parse HEAD
git status --short --untracked-files=all
git diff --stat
git diff --cached --stat
git ls-files AGENTS.md README.md PROJECT_STATE.md docs infra
git status --short --ignored=matching
~~~

### Danh tính đã xác minh

| Thuộc tính | Kết quả tại mốc bàn giao |
|---|---|
| Repo chuẩn | [CaoSangg/Read-Novelll](https://github.com/CaoSangg/Read-Novelll), GitHub ID `1446772454`, default branch `main` |
| Tên cũ | Developer chủ động đổi tên. `origin` local vẫn dùng `CaoSangg/KVTD-Read_And_Play`. GitHub trả cùng ID và tên chuẩn cho cả hai. Không tạo repo thứ hai. Dùng tên chuẩn trong cấu hình mới. |
| Nhánh phát triển | `feature/aws-migration` tại `D:/MyProject` |
| HEAD local và GitHub khi kiểm tra | [a70bf3d8cf3cdf71ce770c399686c991aca4558f](https://github.com/CaoSangg/Read-Novelll/commit/a70bf3d8cf3cdf71ce770c399686c991aca4558f) |
| Khác biệt local | SHA trên chưa chứa `infra/`, bản trạng thái này hay hai báo cáo 7A/7A.1. Trước đồng bộ, `AGENTS.md` đã được chỉnh local. Clone đúng SHA vẫn thấy mốc cũ trong AGENTS và README chỉ có tiêu đề. Kiểm lại sau khi developer commit và push. |

## Tiến độ chính thức

| Bước | Trạng thái và bằng chứng |
|---|---|
| 1–4 | **COMPLETED / ACCEPTED** theo developer. Audit Supabase, schema và pool, Auth/session, UI và Reader Engine. Checkpoint Reader `1ab1c53`. |
| 5 | **ACCEPTED** tại `9f09868`. Docker ARM64 Python 3.12, non-root, Compose và healthcheck. Chưa kiểm chứng trên EC2 Graviton. |
| 6 CI | **ACCEPTED**. CI `1203cab`, hotfix `a70bf3d8` bỏ phụ thuộc Next.js bị ignore. [Run #2](https://github.com/CaoSangg/Read-Novelll/actions/runs/48947070713) cho push đúng SHA có 4/4 SUCCESS. |
| 6 AWS CD | **DESIGN ONLY**. Chưa có workflow phát hành lên ECR hoặc triển khai AWS. Workflow production hiện có dùng Vercel. |
| 7A | **DESIGN READY**. Agent 7A báo cáo local PASS. Đợt bàn giao xác minh lại nguồn và Terraform mock. Chưa có plan trên AWS thật hoặc bằng chứng vận hành. |
| 7A.1 | **IN PROGRESS**. Đồng bộ tài liệu, kiểm kê, lập kế hoạch. Chờ developer review và chốt cách tách các đợt provision. |
| 7B | **NOT STARTED / NOT AUTHORIZED**. Chưa kiểm tra account cá nhân, chưa duyệt cấp tài nguyên. |
| 8 | **PENDING**. Kiểm tra EBS theo volume ID và UUID, chặn khởi động nếu mount sai, cấu hình PostgreSQL production, backup và diễn tập restore. |
| 9 | **PENDING**. Diễn tập migration trong PostgreSQL local cô lập sau phê duyệt. Đối chiếu người dùng, identities, chương, Resume, Completion, Bookmark và thời gian chạy. Không thử ghi lên production. |
| 10 | **PENDING**. Deploy và kiểm tra EC2, phê duyệt riêng cho snapshot cuối, migration, DNS, cutover và xử lý production cũ. Cần phương án bảo toàn dữ liệu phát sinh nếu rollback. |

## Quyết định developer đã chốt

**Đích cuối là AWS EC2**. Cần triển khai thật trong thời gian giới hạn, kiểm thử đầu cuối, lưu bằng chứng demo/CV đã che dữ liệu nhạy cảm và có thể khôi phục sau khi dừng hoặc thu hồi. Giữ Next.js/Supabase/Vercel cho tới cutover được duyệt. Không merge `main`, đổi DNS, tắt Vercel hoặc chuyển dữ liệu theo tài liệu này.

**Phương án B + ECR**

- Terraform và Ansible quản lý 2 EC2 Graviton ARM64 Ubuntu 24.04. Baseline `t4g.small` cần đo tải. VPC `10.0.0.0/16`, hai subnet, SG riêng. Không NAT Gateway trong baseline. K3s, Kubernetes, EKS và Harbor ngoài phạm vi.
- App public `10.0.1.0/24` chạy Caddy HTTPS và FastAPI/Jinja2/JavaScript thuần qua Docker Compose. Một Uvicorn worker do rate limiter in-memory. Chỉ 80/443 công khai, SSH từ IP quản trị /32 được duyệt.
- DB private `10.0.2.0/24` chạy PostgreSQL 16 + pgvector, EBS data gp3 50 GiB mã hóa. DB không có IP public. TCP 5432 và SSH ProxyJump chỉ từ SG App. S3 Gateway phục vụ backup. Đề xuất chuyển gói và image ARM64 offline qua SSH, kiểm chữ ký, hash và tập dependency trước khi dùng.
- GitHub Actions, OIDC giới hạn repo và environment, ECR Private, tag bất biến, deploy và rollback bằng digest. Phải duyệt kênh triển khai, kiểm tra subject thực tế và bảo vệ nhánh trước khi bật publisher. Đổi tên repo đã giải quyết xong.

## Tài khoản và chi phí còn mở

**Ưu tiên AWS cá nhân** theo developer. Lần kiểm tra Academy trước đây bị explicit deny với `ec2:DescribeVpcs` tại `us-east-1`. Không vượt deny hoặc suy ra account trống. Kết quả đó không xác định quyền của account cá nhân. Chưa xác minh identity, quyền, Region, quota, credits, giá thực trả hoặc Billing/Budgets của account đích.

| Kịch bản tham khảo từ 7A | Singapore | N. Virginia |
|---|---:|---:|
| 730 giờ/tháng | 46,72 USD | 38,48 USD |
| 80 giờ/tháng mỗi máy, giữ EIP và storage | 19,16 USD | 16,64 USD |

Dự toán lịch sử chưa trừ credits, chưa phải giá được duyệt. Mục tiêu 55 USD/tháng, cảnh báo 80% tại 44 USD. Budget không chặn chi tiêu. Cần tính lại theo thời gian demo thực tế, phí sau khi stop và thời hạn giữ backup. Chưa chọn Region.

## Quyết định tiếp theo

- **7A.1 local** — review nguồn chưa commit. Chốt đề xuất tách root/state hoặc revision được duyệt theo đợt. Root hiện gom cả network và compute. Lập test quyền tối thiểu, chi phí, bootstrap offline và tiêu chí bảo vệ dữ liệu. Không thay đổi hạ tầng từ tài liệu này.
- **7B.0 chỉ đọc** — chờ developer duyệt 7A.1 và chỉ định account, role, Region được phép kiểm tra. Thu bằng chứng identity, inventory, quota, quyền và chi phí đã che thông tin. Nếu thiếu quyền, dừng và báo.
- **7B theo đợt** — mỗi đợt có phạm vi, plan, chi phí, tiêu chí dừng và rollback được duyệt riêng. Tách backend và Budget, mạng và IAM, compute và bootstrap. Không format, mount, init DB hoặc nạp dữ liệu trong 7B.
- **Bằng chứng cuối** — lưu SHA, CI, digest, kiểm tra HTTPS, health/readiness, Reader Guest/Auth, restore và rollback. Trước khi thu hồi cần xác minh bản sao, quyền khôi phục, lịch giữ dữ liệu và chi phí còn lại. Developer quyết định riêng về thu hồi.

[README](README.md) hướng dẫn chạy local. Bản thiết kế gốc `STEP7A_INFRA_DESIGN_REPORT.md` ở root. Checklist và báo cáo 5/6 trong `docs/` có thể vắng mặt trong clone. `docs/phase0.md` là tài liệu lịch sử.
