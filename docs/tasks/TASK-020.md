# TASK-020: Tích hợp trên testing và duyệt từng đợt vào main

| Field | Value |
|---|---|
| ID | TASK-020 |
| Status | Done |
| Milestone | M1 |
| Risk | Low |
| Owner | Human: Quan Dao Minh / AI role: Codex |
| Issue / PR | [#59](https://github.com/quanvlg/agent-platform/pull/59) → testing |
| Priority | P0 |
| Dependencies | - |
| Wave / Parallel | 2 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Codex |
| AI / Model / Reasoning | ChatGPT / GPT-6 / TBD |
| Verification environment | macOS và GitHub Actions ubuntu-24.04 |
| Reviewer | Tự review tài liệu theo QUALITY_GATES §2 |

## Goal

Worker tự hoàn tất PR vào `testing`. Owner hoặc Boss Control xem toàn bộ thay đổi, quyết định đợt vào `main` rồi giao một agent xử lý.

## Context / evidence

PR #41 đã thiết lập `testing`. Tại df91ab1, AGENTS §5 còn yêu cầu Human merge và chưa có bước duyệt trước khi mở PR tổng hợp.

## Scope

- Cập nhật quy tắc, hướng dẫn vận hành, mẫu và lệnh Markdown của platform.
- Không sửa CI, ruleset, bootstrap, repo sản phẩm hoặc thực hiện PR vào `main`.

## Acceptance criteria
- [x] AC1: Phân quyền thống nhất cho Worker, Reviewer, Boss Control, Owner và agent được giao.
- [x] AC2: Mẫu và lệnh báo cáo bao quát toàn bộ diff, bằng chứng và quyết định trước PR.
- [x] AC3: Hướng dẫn chặn sai nhánh, thiếu review, CI lỗi, xung đột hoặc SHA đổi và quy định kiểm tra sau merge.
- [x] AC4: Đối chiếu thử một đợt thực tế, kiểm tra tiến độ, diff và kết quả kiểm tra cục bộ.

## Plan

1. Đồng bộ nguồn quy tắc và quy trình giao việc.
2. Thêm báo cáo, hướng dẫn duyệt và kiểm tra cả hai loại PR.
3. Thử với hai nhánh remote, ghi kết quả và mở PR vào `testing`.

## Verification

Chạy `bash scripts/check-progress.sh`, `bash scripts/check.sh`, `git diff --check`. Soát hướng dẫn và thử báo cáo theo RUNBOOK §1 mà không mở PR vào main.

## Risk / rollback

Quy tắc vận hành dựa vào người và agent. Nếu phát hiện phân quyền sai, dừng merge, báo Owner và hoàn nguyên tài liệu qua PR vào testing.

## Báo cáo thử ngày 2026-12-23 · Chưa sẵn sàng

[Phạm vi so sánh](https://github.com/quanvlg/agent-platform/compare/c460150c0065ca7e16b5c2fa409acbefa74d75a7...df91ab19fa9375fe4232acb0dbcbc721c523c412) từ `main` c460150 đến `testing` df91ab1. Có 83 commit, 70 file (+5628/−424), 14 PR #41–#54 thuộc 7 task theo nhánh PR. Không có commit trực tiếp trên đường first-parent của đợt. Đây là ảnh chụp trước TASK-020, không dùng làm phê duyệt.

| Nhóm | Kết quả và giới hạn | Bằng chứng |
|---|---|---|
| Tính năng | Báo cáo Markdown tính bảy chỉ số MVP từ sổ cái và CSV. Chỉ xác minh trên dữ liệu thử. | TASK-012 #44, Handoff W012-1, 21/21 test |
| Nâng cấp | Nối luồng mở PR SPEC và code, có vòng sửa thứ hai và bộ thử cách ly. Chưa chứng minh chạy đầu cuối trên GitHub. | TASK-009 #45, TASK-010 #50 #54, TASK-011 #43 #51 |
| Sửa lỗi | Ghi token khi model lỗi, phát hiện binary, che địa chỉ gateway, bảo vệ bộ chấm và xử lý tranh chấp khi dọn run. | TASK-009 #42 #47 #53, TASK-006 #46, TASK-007 #49, các test Bats tương ứng |
| Khác | Thêm nhánh tích hợp, cập nhật tiến độ, hướng dẫn Worker và checklist thử thật. | TASK-002 #41, TASK-006 #48, TASK-011 #52 |

- [CI testing](https://github.com/quanvlg/agent-platform/actions/runs/51225030937) đạt trên df91ab1. Chưa đủ bằng chứng review cho cả đợt. Cần kiểm tra cách ly, khóa, log và quyền publish với App thật theo RUNBOOK §3. Boss Control tổng hợp lại sau khi có kết quả. PR #55–#58 còn mở tại thời điểm đối chiếu.
- Các thay đổi liên quan cùng luồng plan/build nên cần đánh giá chung khi vượt 400 dòng. Chưa nâng SHA repo sản phẩm. Nếu lỗi, giữ SHA cũ và sửa hoặc hoàn nguyên qua PR vào testing.
- Chưa xin duyệt, chưa giao agent, không có PR tổng hợp. Mọi SHA mới đều cần báo cáo mới.

## Handoff

- 2026-12-23 · [#59](https://github.com/quanvlg/agent-platform/pull/59) đã vào `testing` tại `7e057be`, [CI sau merge](https://github.com/quanvlg/agent-platform/actions/runs/51247539280) đạt 5/5. Owner yêu cầu ghi rõ chỉ dẫn ngay đầu AGENTS và CLAUDE và áp dụng cho các nhánh đang làm. Đồng bộ từ `testing` vào nhánh công việc, giữ nguyên diff của từng task. Chỉ đẩy nhánh đã có PR, không xuất bản nhánh cục bộ.

- Đã cập nhật quy tắc gốc, tài liệu dự án và vận hành, hướng dẫn Worker, các lệnh Claude, mẫu PR, task, review và báo cáo. Không thay đổi mã thực thi hay cấu hình GitHub.
- Đã thử đối chiếu bằng git và GitHub CLI theo §1.2. Đã soát các tình huống thiếu review, CI chưa đạt, xung đột và SHA đổi trong hướng dẫn. Chưa chạy thao tác merge vào main vì ngoài phạm vi.
- macOS 27.3 · `bash scripts/check-progress.sh` đạt (19 task), `git diff --check` đạt. `bash scripts/check.sh` lần đầu lỗi DNS npm, chạy lại có mạng. Lần hai trả mã 0. Bats admin, ai và ci đạt, 4 ca Linux bỏ qua trên macOS, fixtures và isolation không chứa ca Bats riêng. Máy thiếu ShellCheck, actionlint và zizmor.
- Tự review diff #59 chỉ gồm 25 file Markdown và kiểm 24 liên kết nội bộ trên e92e664. [CI Ubuntu của PR](https://github.com/quanvlg/agent-platform/actions/runs/51246540928) đạt 5/5, gồm lint và `ci-gate`. Kiểm lại [Checks của #59](https://github.com/quanvlg/agent-platform/pull/59/checks) trên commit cuối trước merge.
- Hoàn tất AC1–AC4 của tài liệu. Đích tích hợp là `testing`. Chưa đưa vào `main`, cần quyết định riêng cho đợt đó.
- Rủi ro còn lại là testing chưa có ruleset. Quy trình dựa trên Worker kiểm tra trước merge. Chưa xác minh mức reasoning của phiên Codex.
