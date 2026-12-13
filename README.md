# S-ReadNovel

Ứng dụng đọc truyện tiếng Việt với mục lục, đọc tiếp, xác nhận hoàn thành chương và đánh dấu trang. Khách lưu dữ liệu trên thiết bị. Tài khoản lưu dữ liệu theo người dùng trong PostgreSQL. Đăng nhập không tự nhập dữ liệu khách. AI/RAG thuộc giai đoạn sau.

**Phase 1.5 · 12/12/2026** — Nhánh `feature/aws-migration` đã nghiệm thu Bước 1–6. [FastAPI CI #2](https://github.com/CaoSangg/Read-Novelll/actions/runs/48947070713) thành công 4/4 job. Thiết kế AWS 7A đã sẵn sàng để review. Đang bàn giao 7A.1. AWS CD mới ở mức thiết kế, 7B chưa bắt đầu và chưa được phép triển khai.

Đọc [PROJECT_STATE.md](PROJECT_STATE.md) để biết quyết định hiện hành, [AGENTS.md](AGENTS.md) để biết quy tắc phát triển và [báo cáo bàn giao](STEP7A1_HANDOFF_REPORT.md) để xem bằng chứng cùng điều kiện tiếp tục.

## Chạy local bằng Docker Compose

Cần Git, PowerShell và Docker với Compose v2 chạy Linux containers. Dùng thư mục gốc của [CaoSangg/Read-Novelll](https://github.com/CaoSangg/Read-Novelll) trên nhánh `feature/aws-migration`. Cổng `127.0.0.1:8000` phải trống. Không cần AWS, Node.js hoặc Supabase cho cách chạy này.

**Lần đầu với volume mới**, tạo `.env.step5` một lần. Nếu máy đã có volume PostgreSQL của project `readnovel-step5-local`, dùng lại file tương ứng. Nếu thiếu file, khôi phục thông tin ban đầu trước khi chạy. Mật khẩu mới không cập nhật DB đã khởi tạo. Dùng phiên PowerShell không đặt sẵn hai biến `READNOVEL_LOCAL_*` để tránh ghi đè cấu hình khi Compose đọc file.

~~~powershell
if (-not (Test-Path -LiteralPath '.env.step5')) {
    @(
        "READNOVEL_LOCAL_DB_PASSWORD=$([Guid]::NewGuid().ToString('N'))"
        "READNOVEL_LOCAL_SECRET_KEY=$([Guid]::NewGuid().ToString('N'))$([Guid]::NewGuid().ToString('N'))"
    ) | Out-File -FilePath '.env.step5' -Encoding ascii -NoClobber
}
~~~

**Khởi động và kiểm tra** trong cùng thư mục. Dừng lại nếu lệnh kiểm tra cấu hình báo lỗi.

~~~powershell
docker compose --env-file .env.step5 -f docker-compose.local.yml config --quiet
docker compose --env-file .env.step5 -f docker-compose.local.yml up --build -d --wait
Invoke-RestMethod http://127.0.0.1:8000/api/health
Invoke-RestMethod http://127.0.0.1:8000/api/health/readiness
~~~

Mở [trang chủ](http://127.0.0.1:8000/) hoặc [chương đầu](http://127.0.0.1:8000/novel/khau-van-tien-dao/1). Hai endpoint cần trả HTTP 200. Liveness xác nhận tiến trình hoạt động. Readiness kiểm tra kết nối DB qua pool. Nếu chưa sẵn sàng, xem `docker compose --env-file .env.step5 -f docker-compose.local.yml ps` và kiểm tra đúng cặp file cấu hình với volume.

**Dừng và giữ dữ liệu** bằng lệnh sau.

~~~powershell
docker compose --env-file .env.step5 -f docker-compose.local.yml stop
~~~

[Compose local](docker-compose.local.yml) dùng PostgreSQL 16 + pgvector, không publish cổng DB. [Bootstrap](db/compose-init/00-bootstrap.sql) chạy migrations 001–004 và seed demo trên volume trống. Giữ nguyên DB test cũ. Không dùng seed này cho production hoặc đưa file môi trường vào Git.

## Kiến trúc và mục tiêu

| Phần | Thiết kế |
|---|---|
| Ứng dụng | Python 3.12, FastAPI, Jinja2, JavaScript thuần, Psycopg 3, một Uvicorn worker |
| EC2 App | Graviton ARM64, Ubuntu 24.04, Docker Compose, Caddy HTTPS và FastAPI |
| EC2 DB | Subnet private, PostgreSQL 16 + pgvector, EBS gp3 50 GiB, backup S3 qua Gateway Endpoint |
| Vận hành | Terraform, Ansible, ECR Private, GitHub Actions và AWS OIDC theo thiết kế |

Đích cuối là AWS EC2. Dự kiến chạy ngắn hạn để kiểm thử, ghi bằng chứng demo/CV rồi dừng hoặc thu hồi có kiểm soát. Hệ thống Next.js/Supabase/Vercel vẫn phục vụ production cũ. Push lên `main` kích hoạt [workflow Vercel](.github/workflows/deploy-production.yaml). Giữ nguyên production, DNS và `main` đến khi có phê duyệt cutover.
