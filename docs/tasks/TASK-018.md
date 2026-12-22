# TASK-018 — Mutation testing

| Field | Value |
|---|---|
| ID | TASK-018 |
| Status | Not Started |
| Priority | P2 |
| Dependencies | TASK-017 |
| Wave / Parallel | 13 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M6 |
| Risk | Medium |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Đo xem test có thật sự bắt lỗi không, bằng cách cố ý làm hỏng code trong file vừa thay đổi rồi xem test có đỏ không.

## Context / evidence
- Chỉ làm khi TASK-015 chọn. Công cụ và ngưỡng chưa chọn.

## Acceptance criteria
- [ ] AC1 (F-05): Phát hiện các thay đổi hỏng đã biết theo ngưỡng Owner duyệt.
- [ ] AC2 (F-05): Thời gian CI tăng thêm nằm trong giới hạn Owner đặt.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W018-1 | Thử và chọn công cụ | Vừa | TASK-015 | Chờ |
| W018-2 | Job tư vấn trong CI dùng chung | Vừa | W018-1 | Chờ |
| W018-3 | Quyết định có bắt buộc không | Owner | W018-2 | Chờ |

### W018-1 · Thử và chọn công cụ
- Thử ít nhất một công cụ cho TypeScript và một cho Python trên `tests/fixtures/`. So: chạy được với phiên bản Vitest và pytest đang dùng, chỉ chạy trên file thay đổi, thời gian, cách bỏ qua thay đổi không đổi hành vi. Ghi thành ADR đề xuất.

### W018-2 · Job tư vấn trong CI dùng chung
- Thêm job vào `product-ci.yml`, tắt mặc định bằng input, **không** đưa vào `ci-gate`. Kết quả ghi vào phần tóm tắt của run. Có `timeout-minutes`; quá giờ là "chưa đủ dữ liệu", không phải đạt.
- Kiểm bằng dự án mẫu có một test cố ý yếu.

### W018-3 · Quyết định có bắt buộc không
- Sau ít nhất 10 PR, Owner chọn: bắt buộc với một ngưỡng, giữ tư vấn, hoặc tắt.

## Verification
- Tests: dự án mẫu với kết quả biết trước.

## Risk / rollback
- Risk: CI chậm và tốn thời gian xem kết quả không quan trọng.
- Rollback: tắt input.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
