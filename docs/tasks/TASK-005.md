# TASK-005 — Trang review kiến trúc

| Field | Value |
|---|---|
| ID | TASK-005 |
| Status | Done |
| Milestone | M0 |
| Risk | Low |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Priority | P1 |
| Dependencies | - |
| Wave / Parallel | 1 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Codex |
| AI / Model / Reasoning | ChatGPT / gpt-6.2-sol / Medium |
| Verification environment | Trình duyệt trên macOS |
| Reviewer | Owner |
| Issue / PR | [#3](https://github.com/quanvlg/agent-platform/pull/3) |

## Goal
Cho phép Owner đối chiếu mã M2 với kế hoạch v2.1 và rà các quyết định trước khi chạy model.

## Scope
Trang tĩnh độc lập trong `docs/review/`, README và tiến độ. Không kết nối dịch vụ, thay đổi workflow hay cấp quyền.

## Acceptance criteria
- [x] Xem được sơ đồ, vai trò, quyền và khác biệt giữa hai phiên bản.
- [x] Xem được mốc triển khai, rủi ro và đề xuất đo MVP.
- [x] Dùng được trực tiếp từ file, không tải thư viện bên ngoài.

## Plan
Đối chiếu DESIGN_v2, ARCHITECTURE, PROGRESS và agent.yml. Vẽ sơ đồ, thêm nội dung chi tiết rồi kiểm tra tương tác.

## Verification
Kiểm tra trình duyệt, cú pháp JavaScript, tiến độ và diff.

## Risk / rollback
Trang phản ánh thời điểm rà soát. Kiểm tra ngày và SHA khi cập nhật. Có thể hoàn nguyên riêng trang cùng liên kết README.

## Handoff
- Hoàn thành 3 AC ở mức mã nguồn. File thay đổi gồm `docs/review/index.html`, README, PROGRESS và task này.
- macOS, Node 26.13.0. Kiểm tra script bằng Node với DOM giả lập đạt 18/18 lựa chọn, đủ 8 mốc. HTTP local trả 200. `bash scripts/check-progress.sh` đạt 5 task. `git diff --check` đạt.
- 2026-12-17, Chrome headless trên macOS: 9 nút ở hai chế độ đạt 18/18, không có lỗi console, không tải tài nguyên ngoài, không tràn ngang ở bề rộng 390px. Bản in A4 4 trang đủ nội dung, 5 mục duyệt đều mở. Trang 2 và 3 còn khoảng trắng lớn, chỉ ảnh hưởng thẩm mỹ.
- Ngày 2026-12-16 chưa kiểm trực quan vì không kết nối được dịch vụ điều khiển trình duyệt. Không chạy lại CI của platform vì chỉ bổ sung tài liệu tĩnh.
- Tests run + results: 2026-12-22, Chromium headless trên macOS: 18/18 lựa chọn đúng, không tràn ngang ở 1280px và 500px, không tải tài nguyên ngoài, bản in 4 trang đủ nội dung. Chưa thử lại ở 390px.
- Owner duyệt và chuyển Done ngày 2026-12-22, đồng ý xoá trang vì lặp lại tài liệu thiết kế. Bản cuối của `docs/review/index.html` ở commit `edb9c3c`.
