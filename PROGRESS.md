# PROGRESS — Human & AI Project Dashboard

> File này là dashboard gọn: mỗi task một dòng. Chi tiết và phần handoff nằm trong `docs/tasks/TASK-NNN.md`. Quy tắc cập nhật xem `docs/tasks/README.md`. `bash scripts/check-progress.sh` kiểm tra bảng này có khớp với các task file hay không.

## 1. Project status

| Field | Value |
|---|---|
| Project | agent-platform |
| Overall status | Build. Mã GĐ1–GĐ2 xong, chờ cài đặt trên GitHub |
| Current milestone | M1 |
| Updated at | 2026-12-22 |
| Human Owner | Quan Dao Minh |

## 2. Milestones

Theo [kế hoạch v2.1](docs/DESIGN_v2.md#thứ-tự-triển-khai), mỗi mốc cần đủ AC của task và bằng chứng trước khi chuyển tiếp. M5 cho phép Owner ghi quyết định bỏ qua kèm kết quả đo.

| ID | Outcome | Status | Acceptance evidence | Owner |
|---|---|---|---|---|
| M0 | Chốt scope, rủi ro, stack và AC đầu tiên | In Progress | TASK-001 và TASK-004 Done | Human |
| M1 | GĐ1 Nền: `ci-gate` bắt buộc, ruleset, template repo sản phẩm | Blocked | TASK-002: 5 PR thử, ruleset, CI main, chốt R-01 | Human/AI |
| M2 | GĐ2 Khoá và vận hành: khoá ref, janitor, `AI_ENABLED`, sổ cái (job giả) | Blocked | TASK-003: 8 kịch bản, 3 giả định, review và bug hunt | Human/AI |
| M2.5 | Kiểm chứng trước khi gọi model | Not Started | Test theo AC, chuyển SPEC, phục hồi, sổ cái và ghi token đạt | Human/AI |
| M3 | GĐ3 `ai:plan`: Boss, script kiểm test, PR spec | Not Started | Owner duyệt 3–5 SPEC thật | Human/AI |
| M4 | GĐ4 `ai:build` cho `size:S` | Not Started | 10 issue S, kiểm chứng MVP và quyết định theo KPI | Human/AI |
| M5 | GĐ5 `run_checks` | Not Started | Owner ghi quyết định dựa trên tỷ lệ xanh vòng đầu, token và cách ly | Human/AI |
| M6 | GĐ6 `review.yml`, mutation testing, `size:M` | Not Started | Owner đánh giá riêng từng tính năng sau MVP | Human/AI |

Status hợp lệ: `Not Started`, `Ready`, `In Progress`, `Blocked`, `In Review`, `Done`.

## 3. Tasks

Xem [phân công và phụ thuộc](docs/DELIVERY_PLAN.md#6-task-assignment). Chỉ task có file mới vào bảng này. Mỗi agent chỉ sửa dòng của task mình đang làm. Cột Status phải khớp với task file.

| ID | Task | Milestone | Risk | Owner | Status | Branch / PR |
|---|---|---|---|---|---|---|
| TASK-001 | Bootstrap: điền các mục [TBD] của dự án | M0 | Low | Human + AI | In Progress | `docs/TASK-001-delivery-plan` (bản đầu `a5eb309`) |
| TASK-002 | GĐ1 Nền: CI bắt buộc, ruleset, template repo sản phẩm | M1 | Medium | Human + AI | Blocked | `feat/TASK-002-ci-foundation` · `01ff4f0` |
| TASK-003 | GĐ2 Khoá và vận hành: khoá ref, gate, finalize, janitor, sổ cái | M2 | High | Human + AI | Blocked | `feat/TASK-003-lock-ops` · `6ae8db8` |
| TASK-004 | Kế hoạch v2.1 và tiêu chí kiểm soát rủi ro | M0 | Low | Human + AI | In Progress | `docs/TASK-004-plan-v2-1` |
| TASK-005 | Trang review kiến trúc v2.1 | M0 | Low | Human + AI | In Progress | `docs/TASK-005-architecture-review` |
| TASK-006 | Kiểm test theo từng AC | M2.5 | Medium | Human + AI | Not Started | Draft trong DELIVERY_PLAN |
| TASK-007 | Phục hồi run và PR | M2.5 | High | Human + AI | Not Started | Draft trong DELIVERY_PLAN |
| TASK-008 | Đo token và đối soát | M2.5 | High | Human + AI | Not Started | Draft trong DELIVERY_PLAN |

## 4. Decisions (scope / process)

Quyết định kiến trúc ghi bằng ADR trong `docs/ARCHITECTURE.md`. Bảng này chỉ ghi quyết định về scope, ưu tiên và quy trình.

| Date | Decision | Reason | Approved by |
|---|---|---|---|
| 2026-12-07 | Thiết kế v2 (`docs/DESIGN_v2.md`): 3 workflow, 3 vùng tin cậy, GitHub Free, repo public | Rà soát vận hành | Owner |
| 2026-12-08 | Triển khai theo 6 giai đoạn; platform tách repo riêng; repo sản phẩm là monorepo TS + Python | Phương án triển khai (plan mode) | Owner |
| 2026-12-13 | Repo theo engineering-template: task file + `PROGRESS.md`; mỗi giai đoạn là một milestone | Chuẩn hoá quy trình cho người và agent | Owner (yêu cầu chuẩn hoá) |
| 2026-12-13 | Kích thước PR của repo này theo `QUALITY_GATES.md` §3 (~400 dòng). Lần đầu đưa GĐ1–GĐ2 lên sẽ vượt ngưỡng: tách thành 3 PR theo TASK-001/002/003 | Dễ review | Owner (2026-12-17, chấp nhận 3 PR vượt ngưỡng) |
| 2026-12-17 | Không đặt trần tiền. Giữ giới hạn số vòng và thời gian, đo token và ưu tiên tiết kiệm token | OmniRoute miễn phí, gói thuê bao đã có giới hạn | Owner |
| 2026-12-17 | Repo thử là `quanvlg/test_multi_agents`, đã chuyển public | Ruleset miễn phí cần repo public | Owner |
| 2026-12-17 | Owner được bypass lượt duyệt của code owner trên repo sản phẩm, vẫn bắt buộc PR và CI xanh | Gỡ R-01 | Owner |
| 2026-12-17 | Codex `gpt-6.2-sol` làm Implementer, reasoning high cho task High, medium cho task còn lại. Claude review độc lập | Đủ chất lượng và tiết kiệm token | Owner |
| 2026-12-22 | Chỉ phát triển v2.1; bản Worker trên Mac lưu ở nhánh local `archive/mac-worker-design` (ADR-006) | v2.1 có mã, test và cách ly mạnh hơn | Owner giao chọn |
| 2026-12-22 | Giảm phiên model mỗi issue, script duyệt test (ADR-007) | Tiết kiệm token | Owner duyệt hướng |
| 2026-12-22 | Bảo vệ `main` của `test_multi_agents`: bắt buộc PR và `e2-verify` | Chặn ghi thẳng vào `main` trước khi cài App | Owner |
| 2026-12-22 | Làm task theo thứ tự số. Claude Code và Codex đều được nhận code; model review phải mạnh hơn model viết. Thay phân công ngày 2026-12-17 | Linh hoạt và tiết kiệm token | Owner |
| 2026-12-22 | Repo sản phẩm dùng npm, bỏ pnpm khỏi mẫu (TASK-002) | Repo thử đang dùng npm; một đường cài dễ bảo trì hơn | Owner |

## 5. Risks & blockers

| ID | Risk / Blocker | Impact | Mitigation / Next action | Owner |
|---|---|---|---|---|
| B-01 | PR #1 và #2 đã vào `main` (`13da146`); PR #3 và #4 còn mở. `agent-platform` chưa có ruleset. Repo thử đã có ruleset tạm (`docs/RUNBOOK.md` §1), chưa chỉnh theo mẫu. Chưa xác minh GitHub App, environment, biến repo, nhánh `ledger` | TASK-002, TASK-003 không kiểm chứng được trên GitHub | Owner review và merge PR #3, #4, rồi làm `README.md` "Cài đặt" GĐ1 và GĐ2 | Owner |
| R-01 | Ruleset repo sản phẩm bắt buộc code owner duyệt, nên PR do Owner tự mở không merge được | Owner không tự sửa tay được trên repo sản phẩm | Đã chốt ngày 2026-12-17: Owner được bypass lượt duyệt. Tách ruleset trong TASK-002, áp khi cài đặt GĐ1 | Owner |
| R-02 | Ba giả định về hành vi GitHub chưa kiểm (`docs/ARCHITECTURE.md` "Open questions") | Khoá hoặc secret không hoạt động như thiết kế | Kiểm đầu tiên khi cài đặt GĐ2; có phương án dự phòng `LOCK_REF` | AI + Owner |
| R-03 | TASK-003 (High) chưa có review độc lập và bug hunt | Lỗi logic khoá lọt qua | `/review-task TASK-003` + bug hunt trước khi đặt In Review | AI + Owner |
| R-04 | CI chưa xác minh từng AC và thiếu bước chuyển SPEC | Chấp nhận nhầm lỗi test hoặc chặn code đúng | M2.5 kiểm cả hai stack, giữ nguyên AC và test | AI + Owner |
| R-05 | Chưa đo token và chưa có dữ liệu sau merge | Không biết task nào tốn token, dễ hết lượt gói giữa chừng | TASK-008 ghi token từng lần gọi, dừng sạch khi hết lượt, đối soát mỗi tuần | AI + Owner |
| R-06 | Run quá hạn hoặc lỗi sau khi mở PR | Hai run chồng nhau hoặc PR trùng | M2.5 thử phục hồi, xác minh run cũ đã dừng và kiểm PR hiện có | AI + Owner |
| R-07 | LaunchDaemon của Worker cũ còn trên máy Owner, khởi động lỗi | Khoá của Worker cũ chưa xác nhận đã thu hồi | Gỡ theo `docs/RUNBOOK.md` §2 | Owner |
