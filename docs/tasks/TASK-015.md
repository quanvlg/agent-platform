# TASK-015 — Chọn phần Full đáng làm

| Field | Value |
|---|---|
| ID | TASK-015 |
| Status | Not Started |
| Priority | P2 |
| Dependencies | TASK-012 |
| Wave / Parallel | 10 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | macOS |
| Reviewer | Owner |
| Milestone | M5 |
| Risk | Low |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Dùng số liệu 10 issue để chọn phần nào của bản Full đáng làm, làm theo thứ tự nào, và phần nào bỏ. Bỏ một phần kèm lý do cũng là kết quả hợp lệ.

## Context / evidence
- Dữ liệu: báo cáo của W012-4. Tiêu chí F-01 đến F-06 là đề xuất trong [owner-review](../../owner-review/2-full/05-nghiem-thu.md), Owner chưa duyệt.

## Acceptance criteria
- [ ] AC1 (F-01): Mỗi phần trong bốn phần (cỡ M, reviewer, mutation, `run_checks`) có quyết định làm, hoãn hoặc bỏ, kèm số liệu.
- [ ] AC2: Phần được chọn có ngưỡng nghiệm thu do Owner duyệt, ghi vào `docs/PROJECT.md`.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W015-1 | Bảng phân tích cho bốn phần | Vừa | TASK-012 | Chờ |
| W015-2 | Quyết định và duyệt ngưỡng | Owner | W015-1 | Chờ |
| W015-3 | Chi tiết hoá task được chọn | Khó | W015-2 | Chờ |

### W015-1 · Bảng phân tích cho bốn phần

- **Nhánh:** `docs/TASK-015-w1-analysis`. **Được sửa:** file mới `docs/reports/full-options.md`.
- Trả lời bằng số liệu, không có thì ghi "chưa đủ":

| Phần | Câu hỏi | Nên làm khi |
|---|---|---|
| Cỡ M | Bao nhiêu việc phải chia nhỏ gượng ép? Cỡ S đã đạt ngưỡng chưa? | Cỡ S đạt, và việc bị chia nhỏ là thường gặp |
| Reviewer | Owner bắt được lỗi nào mà CI bỏ lọt? | Có lỗi lặp lại thuộc loại đọc code là thấy |
| Mutation | Có lỗi nào lọt dù test xanh và độ phủ đạt? | Có |
| `run_checks` | Xanh vòng đầu bao nhiêu? Bao nhiêu lỗi sẽ thấy nếu chạy test sớm? | Dưới 60% và phần lớn là loại lỗi đó |

### W015-2 · Quyết định và duyệt ngưỡng

Owner ghi quyết định vào `PROGRESS.md` §4. Phần bị bỏ: đặt task tương ứng `Done` kèm ghi chú "Cancelled" theo [quy tắc task](README.md).

### W015-3 · Chi tiết hoá task được chọn

Bổ sung vào file task được chọn: test cần viết, đầu ra, mã thoát, thay đổi trong CONTRACTS, tương đương mức chi tiết của TASK-009. Các gói ở TASK-016 đến 019 hiện là khung, **chưa giao được cho worker mức Dễ**.

## Verification
- Tests: không có mã mới. Kiểm số liệu trích dẫn khớp báo cáo.

## Risk / rollback
- Risk: làm thêm tính năng vì đã có trong kế hoạch chứ không phải vì cần.
- Rollback: không áp dụng; chỉ là tài liệu.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
