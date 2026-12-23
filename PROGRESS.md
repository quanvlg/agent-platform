# PROGRESS — Human & AI Project Dashboard

> File này là dashboard gọn: mỗi task một dòng. Chi tiết và phần handoff nằm trong `docs/tasks/TASK-NNN.md`. Quy tắc cập nhật xem `docs/tasks/README.md`. `bash scripts/check-progress.sh` kiểm tra bảng này có khớp với các task file hay không.

## 1. Project status

| Field | Value |
|---|---|
| Project | agent-platform |
| Overall status | Build. Mã GĐ1–GĐ2 đã vào `main`; mã offline của hai luồng `ai:plan`, `ai:build` đã xong. Chưa chạy trên GitHub, chưa gọi model thật; chờ Owner cài App và secret |
| Current milestone | M1 |
| Updated at | 2026-12-23 |
| Human Owner | Quan Dao Minh |

## 2. Milestones

Theo [kế hoạch v2.1](docs/DESIGN_v2.md#thứ-tự-triển-khai), mỗi mốc cần đủ AC của task và bằng chứng trước khi chuyển tiếp. M5 cho phép Owner ghi quyết định bỏ qua kèm kết quả đo.

| ID | Outcome | Status | Acceptance evidence | Owner |
|---|---|---|---|---|
| M0 | Chốt scope, rủi ro, stack và AC đầu tiên | Done | TASK-001, 004, 005 Done | Human |
| M1 | GĐ1 Nền: `ci-gate` bắt buộc, ruleset, template repo sản phẩm | In Progress | TASK-002: 5 PR thử, ruleset, CI main | Human/AI |
| M2 | GĐ2 Khoá và vận hành: khoá ref, janitor, `AI_ENABLED`, sổ cái | Blocked | TASK-003: 8 kịch bản, 3 giả định, review và bug hunt. TASK-014: thử tay ba issue | Human/AI |
| M2.5 | Kiểm chứng trước khi gọi model | In Progress | TASK-006, 007, 008: test theo AC, chuyển SPEC, phục hồi, sổ cái và ghi token đạt | Human/AI |
| M3 | GĐ3 `ai:plan`: Boss, script kiểm test, PR spec | In Progress | Owner duyệt 3–5 SPEC thật | Human/AI |
| M4 | GĐ4 `ai:build` cho `size:S` | In Progress | 10 issue S, kiểm chứng MVP và quyết định theo KPI | Human/AI |
| M5 | GĐ5 `run_checks` | Not Started | Owner ghi quyết định dựa trên tỷ lệ xanh vòng đầu, token và cách ly | Human/AI |
| M6 | GĐ6 `review.yml`, mutation testing, `size:M` | Not Started | Owner đánh giá riêng từng tính năng sau MVP | Human/AI |

Status hợp lệ: `Not Started`, `Ready`, `In Progress`, `Blocked`, `In Review`, `Done`.

## 3. Tasks

Xem [phân công và phụ thuộc](docs/DELIVERY_PLAN.md#6-task-assignment). Chỉ task có file mới vào bảng này. Mỗi agent chỉ sửa dòng của task mình đang làm. Cột Status phải khớp với task file. Cột PR ghi nhánh đã chứa PR: `testing` là chưa vào `main`.

| ID | Task | Milestone | Risk | Owner | Status | Branch / PR |
|---|---|---|---|---|---|---|
| TASK-001 | Bootstrap: điền các mục [TBD] của dự án | M0 | Low | Human + AI | Done | #1, #3, #5 |
| TASK-002 | GĐ1 Nền: CI bắt buộc, ruleset, template repo sản phẩm | M1 | Medium | Human + AI | In Progress | main: #1, #5, #8, #9, #10, #11, #22, #23, #24; testing: #41 |
| TASK-003 | GĐ2 Khoá và vận hành: khoá ref, gate, finalize, janitor, sổ cái | M2 | High | Human + AI | Blocked | main: #2, #12, #13 |
| TASK-004 | Kế hoạch v2.1 và tiêu chí kiểm soát rủi ro | M0 | Low | Human + AI | Done | #3, #5 |
| TASK-005 | Trang review kiến trúc v2.1 | M0 | Low | Human + AI | Done | #3; trang đã xoá |
| TASK-006 | Kiểm test theo từng AC | M2.5 | Medium | Human + AI | In Progress | main: #15, #17, #19, #27; testing: #46 |
| TASK-007 | Phục hồi run và PR | M2.5 | High | Human + AI | In Progress | main: #16, #18, #20, #21, #32, #33; testing: #49 |
| TASK-008 | Đo token và đối soát | M2.5 | High | Human + AI | In Progress | main: #28, #29, #31, #38 |
| TASK-009 | Tạo PR SPEC từ issue | M3 | High | Human + AI | In Progress | main: #30, #34, #35, #37; testing: #42, #45, #47, #53 |
| TASK-010 | Build và verify cỡ S | M4 | High | Human + AI | In Progress | main: #39, #40; testing: #50, #54 |
| TASK-011 | Publish PR code | M4 | High | Human + AI | In Progress | main: #36; testing: #43, #51, #52 |
| TASK-012 | Đánh giá MVP bằng 10 issue | M4 | Medium | Human + AI | In Progress | testing: #44 |
| TASK-014 | Thử tay Boss và Worker | M2 | Medium | Human + AI | In Progress | main: #14, #25, #26 |
| TASK-015 | Chọn phần Full đáng làm | M5 | Low | Human + AI | Not Started | — |
| TASK-016 | Issue cỡ M | M6 | Medium | Human + AI | Not Started | — |
| TASK-017 | Reviewer khác hãng | M6 | High | Human + AI | Not Started | — |
| TASK-018 | Mutation testing | M6 | Medium | Human + AI | Not Started | — |
| TASK-019 | run_checks cho Worker | M5 | High | Human + AI | Not Started | — |
| TASK-020 | Quy trình PR testing và main | M1 | Low | Human + AI | Done | testing: [#59](https://github.com/quanvlg/agent-platform/pull/59) · 7e057be · Owner yêu cầu áp dụng cả nhánh đang làm |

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
| 2026-12-22 | Giảm phiên model mỗi issue, script duyệt test (ADR-007) | Tiết kiệm token | Owner |
| 2026-12-22 | Bảo vệ `main` của `test_multi_agents`: bắt buộc PR và `e2-verify` | Chặn ghi thẳng vào `main` trước khi cài App | Owner |
| 2026-12-22 | Làm task theo thứ tự số. Claude Code và Codex đều được nhận code; model review phải mạnh hơn model viết. Thay phân công ngày 2026-12-17 | Linh hoạt và tiết kiệm token | Owner |
| 2026-12-22 | Repo sản phẩm dùng npm, bỏ pnpm khỏi mẫu (TASK-002) | Repo thử đang dùng npm; một đường cài dễ bảo trì hơn | Owner |
| 2026-12-22 | Duyệt ADR-003, ADR-004, ADR-007; đóng M0; xoá trang review kiến trúc | Đủ tiêu chí nghiệm thu; trang lặp lại tài liệu thiết kế | Owner |
| 2026-12-22 | Duyệt 5 đề xuất trong `owner-review/danh-gia.md`: truyền secret theo tên (ADR-005), thử tay ba issue (TASK-014), xác nhận điều khoản trước khi thử, bổ sung V-05 và V-07 đến V-10 vào task có sẵn, kiểm Python bằng dự án mẫu | Chặn lỗi cài đặt; biết sớm AI viết tốt tới đâu | Owner |
| 2026-12-22 | Chia task thành gói việc để nhiều worker làm song song; lộ trình MVP và Full (`docs/ROADMAP.md`) | Worker trình độ thấp vẫn làm được | Owner |
| 2026-12-22 | Owner giao AI chủ động hoàn thiện MVP và tự quyết rồi báo lại; Supervisor đã merge #8 đến #11. Secret, quyền truy cập và thao tác phá huỷ vẫn theo `docs/SECURITY.md` §0 | Đẩy nhanh tiến độ | Owner |
| 2026-12-22 | Chấp nhận ADR-008; làm W006-1 trước khi TASK-003 và TASK-014 đóng | CI đang nhận nhầm test hỏng là đỏ hợp lệ, sửa có ích kể cả khi dừng phần AI | Supervisor, theo uỷ quyền của Owner |
| 2026-12-22 | Chấp nhận ADR-009 và kế hoạch W007-1 đến W007-4, làm trước khi TASK-003 đóng. TASK-008 trở đi vẫn chờ kết quả thử tay (W014-4) | Sửa lỗi có sẵn của khoá; không xây tiếp hạ tầng khi chưa biết AI viết đủ tốt | Supervisor, theo uỷ quyền của Owner |
| 2026-12-22 | Thử tay ba issue bằng Claude Code chính thức trên máy Owner, không qua OmniRoute. Chưa chọn cách gọi model cho bản tự động | Điều khoản gói thuê bao Claude không hợp với gateway chạy tự động (TASK-014, W014-1) | Supervisor, theo uỷ quyền của Owner |
| 2026-12-22 | Làm tiếp phần AI (W014-4). Bắt đầu W008-1 đến W008-3 song song với review của TASK-003 và TASK-007 | Ba issue thử đều đạt; ba gói này dùng dữ liệu giả, không cần secret | Supervisor, theo uỷ quyền của Owner |
| 2026-12-23 | TASK-020 · Worker tự merge PR đủ điều kiện vào testing. Owner hoặc Boss Control duyệt theo SHA và giao agent mở, merge PR tổng hợp vào main | Kiểm soát phạm vi từng đợt của platform | Owner |

## 5. Risks & blockers

| ID | Risk / Blocker | Impact | Mitigation / Next action | Owner |
|---|---|---|---|---|
| B-01 | Ruleset đã áp cho cả hai repo (`docs/RUNBOOK.md` §1). Environment, `AI_ENABLED` và nhánh `ledger` đã tạo ở repo thử. Còn thiếu GitHub App, Tailscale và 7 secret (gồm hai địa chỉ OmniRoute) | TASK-003 không kiểm chứng được trên GitHub | Owner làm `README.md` "Cài đặt" GĐ1 bước 5 và GĐ2 | Owner |
| R-01 | Ruleset repo sản phẩm bắt buộc code owner duyệt, nên PR do Owner tự mở không merge được | Owner không tự sửa tay được trên repo sản phẩm | Đã chốt ngày 2026-12-17: Owner được bypass lượt duyệt. Tách ruleset trong TASK-002, áp khi cài đặt GĐ1 | Owner |
| R-02 | Ba giả định về hành vi GitHub chưa kiểm (`docs/ARCHITECTURE.md` "Open questions") | Khoá hoặc secret không hoạt động như thiết kế | Kiểm đầu tiên khi cài đặt GĐ2; có phương án dự phòng `LOCK_REF` | AI + Owner |
| R-03 | TASK-003 (High) đã có review độc lập lần 1, lỗi đã sửa ở #32, #33. Chưa có bug hunt | Lỗi logic khoá lọt qua | Bug hunt và review sau W003-4, trước khi đặt In Review | AI + Owner |
| R-04 | CI chưa xác minh từng AC và thiếu bước chuyển SPEC | Chấp nhận nhầm lỗi test hoặc chặn code đúng | M2.5 kiểm cả hai stack, giữ nguyên AC và test | AI + Owner |
| R-05 | Chưa đo token và chưa có dữ liệu sau merge | Không biết task nào tốn token, dễ hết lượt gói giữa chừng | TASK-008 ghi token từng lần gọi, dừng sạch khi hết lượt, đối soát mỗi tuần | AI + Owner |
| R-06 | Run quá hạn hoặc lỗi sau khi mở PR | Hai run chồng nhau hoặc PR trùng | M2.5 thử phục hồi, xác minh run cũ đã dừng và kiểm PR hiện có | AI + Owner |
| R-07 | LaunchDaemon của Worker cũ còn trên máy Owner, khởi động lỗi | Khoá của Worker cũ chưa xác nhận đã thu hồi | Gỡ theo `docs/RUNBOOK.md` §2 | Owner |
| R-08 | Chưa xác nhận điều khoản dùng gói thuê bao qua OmniRoute cho việc tự động | Có thể phải đổi cách gọi model | W014-1, trước đợt thử tay | Owner |
| R-09 | Mới có số liệu từ ba issue nhỏ, đều là hàm thuần (TASK-014): cả ba đạt ở vòng 1. Chưa thử việc cần DB, mạng hay nhiều module | Xây hạ tầng cho thứ không dùng được | Đợt 10 issue của TASK-012 | Owner + AI |
