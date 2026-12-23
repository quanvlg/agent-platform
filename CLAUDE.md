# CLAUDE.md

Quy tắc làm việc trong `agent-platform`, repo chứa workflow GitHub Actions dùng chung, script Bash và mẫu khởi tạo repo sản phẩm. Xem [phần Cài đặt trong README](README.md#cài-đặt-thủ-công-owner-làm) để chuẩn bị môi trường.

> GĐ1–GĐ2 đã có mã. Các job agent, verify và publish còn mô phỏng (`.github/workflows/agent.yml:134-170`). Mục nào ghi `[TBD]` thì phải xác minh từ repo thật hoặc hỏi Human Owner. Không tự điền.

> **Owner yêu cầu áp dụng TASK-020 cho cả nhánh đang làm và nhánh mới.** Đọc [AGENTS §5](AGENTS.md#5-git--github-workflow) trước khi xử lý PR. Nhánh công việc đi vào `testing`. Đợt vào `main` phải được duyệt và giao agent trước khi mở PR.

## 1. Thứ tự ưu tiên

1. **Yêu cầu và phê duyệt rõ ràng của Human Owner.** Đây là quyền cao nhất.
2. Các giới hạn an toàn mặc định cho agent (`docs/SECURITY.md` §0). Agent không được tự vượt. Chỉ Owner quyết định vượt, theo đúng quy trình ở §0.
3. Quy tắc riêng của thư mục (ví dụ `CLAUDE.md` trong thư mục con).
4. File này và `AGENTS.md`.
5. `TECHNICAL_BASELINE.md`, `QUALITY_GATES.md`, `docs/TEST_STRATEGY.md`.

Human Owner quyết định cuối cùng về scope, kiến trúc, bảo mật, quyền truy cập, merge và release production.
Khi các nguồn cấp dưới mâu thuẫn nhau, hoặc mâu thuẫn với yêu cầu của Owner: dừng phần việc bị ảnh hưởng, báo rõ xung đột và hỏi Owner. Không tự chọn cách hiểu cho tiện.

## 2. Commands

Đây là nguồn duy nhất cho các lệnh. Chỉ điền sau khi đã xác minh từ package scripts, build config hoặc tài liệu chính thức, và điền trong cùng PR với thay đổi tạo ra lệnh đó. Không đoán.

| Mục đích | Lệnh |
|---|---|
| Install | N/A cho platform. Chuẩn bị Git, Bash, jq, Node.js và npx. Lint cần ShellCheck, actionlint và zizmor. Dùng gh khi thao tác với GitHub. |
| Run local | N/A: workflow chỉ chạy trên GitHub Actions |
| Lint / format | `git ls-files -z '*.sh' tests/ai/fixtures/gh \| xargs -0 shellcheck -x --severity=style` · `actionlint .github/workflows/*.yml bootstrap/product/.github/workflows/*.yml` · `zizmor --offline .github bootstrap/product/.github` |
| Typecheck | N/A |
| Unit tests (toàn bộ) | `LC_ALL=C npx --yes bats@1.13.0 --recursive tests/` (`LC_ALL=C` vì bash 3.2 của macOS lỗi với tên test có dấu) |
| Chạy một test đơn lẻ | `LC_ALL=C npx --yes bats@1.13.0 tests/ai/lock.bats -f "acquire khi trống"` |
| Integration tests | N/A tự động; kịch bản thủ công trên repo thử: `README.md` "Kiểm chứng trên GitHub" |
| Build | N/A |
| Smoke / E2E | Như Integration tests |
| Kiểm tra tiến độ | `bash scripts/check-progress.sh` |
| Kiểm tra gộp, chỉ in lỗi | `bash scripts/check.sh` |

Trong [CI platform](.github/workflows/ci.yml), job `docs` kiểm tra tiến độ. Job `quality` chạy ShellCheck, actionlint qua Docker và Bats. Job `zizmor` dùng `zizmor-action`. Lệnh `--offline` ở trên dành cho local. Check `ci-gate` tổng hợp cả ba job trên và `python-sample`.

## 3. Bản đồ quy tắc (mỗi chủ đề chỉ có một nguồn)

| Chủ đề | Nguồn |
|---|---|
| Vai trò agent, phạm vi sửa, Git/branch/commit/PR | `AGENTS.md` |
| Chuẩn code, config, log, lỗi, I/O, kiến trúc, utils | `TECHNICAL_BASELINE.md` |
| Gate theo rủi ro, Definition of Done, kích thước PR, test integrity | `QUALITY_GATES.md` |
| Tầng test, thiết kế test, bug → test đỏ trước, bug hunt (bug-hunter) | `docs/TEST_STRATEGY.md` |
| Secret, quyền, thao tác phá hủy, dữ liệu nhạy cảm | `docs/SECURITY.md` |
| Scope, MVP, ràng buộc | `docs/PROJECT.md` |
| Kiến trúc đã xác minh, ADR, rollback | `docs/ARCHITECTURE.md` |
| Thuật ngữ, quy tắc nghiệp vụ, trạng thái | `docs/DOMAIN.md` |
| Hướng dẫn thao tác: duyệt đợt vào main, bảo vệ nhánh, gỡ Worker cũ | `docs/RUNBOOK.md` |
| Skill, plugin khuyên dùng | `docs/RECOMMENDED.md` |
| Theo dõi tiến độ, vòng đời task | `PROGRESS.md`, `docs/tasks/README.md` |

## 4. Zero fabrication

- Kiểm tra repo, source, cấu hình, test và tài liệu trước khi kết luận. Không suy luận chỉ từ tên file.
- Không bịa file, symbol, API, schema, biến môi trường, port, lệnh hay hành vi của thư viện.
- Ghi rõ thông tin nào là `Verified`, `Assumption`, hay `[TBD - Cần xác nhận]`. Khi khẳng định hành vi của code, dẫn `file:line`.
- Chưa chạy test, build, deploy thì không nói là đã chạy. Ghi riêng trạng thái pass, fail, skipped và chưa chạy.
- Thiếu dữ liệu mà dữ liệu đó có thể làm thay đổi thiết kế hoặc tính đúng đắn: hỏi Owner trước.

## 5. Chất lượng hơn tốc độ, diff tối thiểu

- Ưu tiên theo thứ tự: đúng → dễ hiểu → dễ test → dễ vận hành → dễ bảo trì.
- YAGNI: không thêm abstraction, layer, framework, dependency, service hay agent chỉ vì "có thể cần sau này". Không tối ưu khi chưa có số liệu.
- Đọc luồng hiện tại trước khi sửa. Diff nhỏ, đúng phạm vi. Không refactor hay format lại phần không liên quan. Theo style đang có.
- Không tạo file, helper hay wrapper chỉ để chuyển tiếp một lệnh đơn giản. Không để lại dead code, debug artifact, hay TODO thiếu task ID.
- **Dừng sửa mù:** cùng một hướng mà đã thử 2 lần vẫn thất bại thì dừng. Thu thập bằng chứng, tìm root cause, đề xuất hướng khác hoặc hỏi Owner. Không thử ngẫu nhiên.

## 6. Quy trình làm task

Mỗi task không tầm thường phải có file `docs/tasks/TASK-NNN.md` (Goal, Scope, AC kiểm chứng được, kế hoạch verification, rủi ro). Chia thành lát cắt nhỏ, mỗi lát review được độc lập.

1. **Inspect:** `git status`, đọc task, tài liệu và code liên quan. Dùng `/start-task`.
2. **Clarify:** ghi assumption và `[TBD]` vào task file. Hỏi những gì ảnh hưởng thiết kế.
3. **Plan:** nêu file/module sẽ sửa và cách kiểm chứng. Task **High risk** (`QUALITY_GATES.md` §2): dùng plan mode và chờ Owner duyệt.
4. **Implement:** thay đổi nhỏ nhất để đạt AC.
5. **Test:** viết hoặc cập nhật test, chạy lệnh ở §2. Task bug: test tái hiện phải đỏ trước khi sửa.
6. **Review:** tự xem lại diff. Task Medium/High: review độc lập (`/review-task` hoặc subagent khác).
7. **Report:** dùng `/finish-task` để điền Handoff và cập nhật `PROGRESS.md`.

Task rủi ro thấp được gộp bước, nhưng không được bỏ bước kiểm chứng và báo cáo.

## 7. Toàn vẹn test

Không xóa, skip hay nới test, và không mock chính hành vi đang cần kiểm chứng, để CI xanh. Chi tiết và ngoại lệ: `QUALITY_GATES.md` §4.

## 8. An toàn Git và production

Không tự force-push, rewrite history đã push, xóa dữ liệu, deploy production hay commit secret. Chỉ commit/push khi được yêu cầu. Quyền merge của Worker vào `testing` và quyền mở, merge PR vào `main` theo từng đợt tuân theo `AGENTS.md` §5.
Quy trình Git: `AGENTS.md` §5. Thao tác cần Owner phê duyệt: `docs/SECURITY.md` §0.

## 9. Hoàn thành

Báo cáo theo mục **Handoff** trong task file (`templates/TASK.md`). Chỉ đặt `Done` khi đạt Definition of Done (`QUALITY_GATES.md` §3). Ngoại lệ phải được Owner chấp nhận và ghi lại.
