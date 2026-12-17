# Bắt đầu với agent-platform

Repo này chứa workflow dùng chung và script Bash. Bạn có thể kiểm thử chúng trên máy cá nhân trước khi có repo sản phẩm hay GitHub App. GĐ2 chỉ kiểm tra kết nối OmniRoute và vòng đời task. [Workflow hiện tại](../.github/workflows/agent.yml#L125-L174) tạo patch rỗng, kiểm tra patch rồi kết thúc mà chưa gọi model hoặc mở PR.

## 1. Kiểm tra bản làm việc

1. Đọc [tiến độ](../PROGRESS.md) và chọn task trong [docs/tasks](tasks/). Kiểm tra nhánh và thay đổi cục bộ trước khi sửa. Bản có đủ GĐ1 và GĐ2 phải chứa cả `product-ci.yml`, `agent.yml` và `janitor.yml` trong `.github/workflows/`.
2. Chuẩn bị Git, Bash, jq, Node.js và npx. Dùng ShellCheck, actionlint và zizmor cho các bước lint. Các script thao tác với GitHub cần GitHub CLI.
3. Chạy các lệnh tại [CLAUDE.md §2](../CLAUDE.md#2-commands) từ thư mục gốc. Kiểm tra tiến độ trước, sau đó chạy lint và Bats. Lần đầu dùng npx có thể cần mạng để tải Bats.
4. Đối chiếu kết quả với [chiến lược kiểm thử](TEST_STRATEGY.md). Bats dùng [gh giả](../tests/ai/fixtures/gh) để mô phỏng API. Ba giả định cần kiểm tra trên GitHub nằm ở [Open questions](ARCHITECTURE.md#open-questions).

## 2. Chuẩn bị repo sản phẩm thử

Owner thực hiện theo [các bước cài đặt](../README.md#cài-đặt-thủ-công-owner-làm). Trước khi bật workflow, kiểm tra các đầu vào sau.

| Thành phần | Điều cần kiểm tra |
|---|---|
| Platform | `CODEOWNERS` đã thay `__GH_OWNER__`. SHA được chọn trên `main` chứa đủ workflow cần gọi. |
| Repo sản phẩm | Thư mục đích có `.git/`. [Script bootstrap](../scripts/admin/bootstrap_product.sh#L12-L41) nhận SHA gồm 40 ký tự hex thường. Đối chiếu từng file bị bỏ qua với [mẫu sản phẩm](../bootstrap/product/) vì script giữ file cũ. |
| Workflow gọi platform | Thay cả `__GH_OWNER__` và `__PLATFORM_SHA__`. Trong mỗi workflow, SHA sau `@` ở `uses` phải trùng với `platform_ref`. |
| Toolchain | [Action setup](../.github/actions/setup/action.yml) đọc `.tool-versions`. Với TypeScript, kiểm tra `nodejs`, `pnpm`, `package.json`, `pnpm-lock.yaml`. Với Python, kiểm tra `python`, `uv`, `pyproject.toml`, `uv.lock`. |
| Coverage | [CI sản phẩm](../.github/workflows/product-ci.yml#L52-L103) thu `coverage/lcov.info` của TypeScript và `coverage.xml` của Python. Tách test chấp nhận khỏi unit test. |
| Issues | Chuẩn bị nhãn kích hoạt `ai:plan`, `ai:build` và nhãn trạng thái `ai:running`, `ai:done`, `ai:failed`. Xem [quy tắc đổi trạng thái](DOMAIN.md#state-transitions). |

## 3. Xác minh trên GitHub

- **Platform** dùng [ruleset platform](../bootstrap/platform/ruleset.json) với check `ci-gate`. Xem kết quả từng job `docs`, `quality` và `zizmor` nếu gate đỏ.
- **Sản phẩm** dùng [ruleset sản phẩm](../bootstrap/product/ruleset.json) với check dự kiến `ci / ci-gate`. Đối chiếu tên hiển thị trên PR thử trước khi áp dụng ruleset.
- Chạy [5 PR thử và 8 kịch bản vận hành](../README.md#kiểm-chứng-trên-github). Ghi URL của PR hoặc run, kết quả mong đợi và thực tế vào Handoff của [TASK-002](tasks/TASK-002.md) và [TASK-003](tasks/TASK-003.md). Giữ giá trị secret ngoài báo cáo.

Nếu cần quay lại phiên bản trước, xem [quy trình rollback](ARCHITECTURE.md#migration-and-rollback) và [quyền phê duyệt](SECURITY.md).

## Agent

Khi tiếp tục bootstrap, đọc `SKILL.md` từ gốc nguồn `project-md-template/engineering-template` nếu có. Dự án đã có TASK-001 và tài liệu riêng. Đối chiếu từng thay đổi với nguồn, giữ Handoff và các file đang sửa, tránh chạy lại setup và tạo bản trùng. Tôn trọng giới hạn sửa file trong AGENTS.md.

1. Kiểm tra Git, đọc Handoff và đối chiếu workflow, script, test với PROJECT và ARCHITECTURE.
2. Nối mã AC từ PROJECT qua DOMAIN, TEST_STRATEGY đến [kế hoạch giao việc](DELIVERY_PLAN.md) và task. Khi chuyển Draft thành File, giữ ID theo [quy tắc task](tasks/README.md).
3. Kiểm tra tiến độ theo CLAUDE §2. Nếu hai repo nằm cạnh nhau, chạy thêm validator từ gốc agent-platform.

```bash
TARGET="$(pwd -P)"
SOURCE="$(cd ../project-md-template/engineering-template && pwd -P)"
bash "$SOURCE/scripts/validate-bootstrap.sh" "$TARGET"
```

Đọc từng cảnh báo và đối chiếu thủ công điều kiện giao việc. Ghi kết quả vào Handoff, cập nhật PROGRESS rồi kiểm tra lại. Validator chỉ có trong repo mẫu. CI platform hiện kiểm tra tiến độ qua `scripts/check-progress.sh`.
