# Tasks — vòng đời và quy tắc

## Tạo task

1. Copy `templates/TASK.md` thành `docs/tasks/TASK-NNN.md`, với `NNN` là số tiếp theo chưa dùng trong cả file task và DELIVERY_PLAN (giữ ID nếu chuyển Draft thành File), đủ 3 chữ số. Hoặc dùng `/start-task <mô tả>`.
2. Điền bảng metadata ở đầu file, Goal, Scope và Acceptance criteria.
3. Đồng bộ metadata với DELIVERY_PLAN §2, §6 và §7. Dùng Priority P0/P1/P2, Dependencies là ID cách nhau bằng dấu phẩy hoặc `-`, Wave / Parallel theo dạng `2 / Yes`. Chép đúng giá trị Máy / OS vào Execution environment và Agent vào Agent. Ghép ba cột AI, Model ID, Reasoning theo dạng `Claude / <model ID> / High`. Khi Ready, thêm prompt dưới tiêu đề `### TASK-NNN` ở §8.
4. Thêm một dòng tương ứng vào bảng §3 của `PROGRESS.md`.

## Gói việc

Task lớn chia thành gói `W<số task>-<n>` trong mục `## Gói việc` của file task. Mỗi gói ghi rõ mức độ, gói cần trước, file được sửa, các bước, cách kiểm và khi nào dừng. Worker làm theo [WORKER_GUIDE](WORKER_GUIDE.md); định dạng dùng chung ở [CONTRACTS](../CONTRACTS.md). Trạng thái gói (`Sẵn sàng`, `Chờ`, `Đang làm`, `Chờ review`, `Xong`) do người điều phối cập nhật.

## Trạng thái

```
Not Started → Ready → In Progress → In Review → Done
                         ↓   ↑
                        Blocked
```

| Status | Điều kiện để vào trạng thái |
|---|---|
| Ready | Đạt gate G0: Goal, Scope, AC kiểm chứng được, mức Risk đã xác định |
| In Progress | Có owner, có branch |
| Blocked | Ghi lý do và next action vào task file và vào `PROGRESS.md` §5 |
| In Review | Đã mở PR, mục Handoff đã điền |
| Done | Đạt Definition of Done (`QUALITY_GATES.md` §3), mọi AC đã tick. AI không tự đặt Done khi task còn cần Human duyệt |

## Tích hợp và trạng thái task

- Worker ghi Handoff hoặc báo cáo gói, mở PR vào `testing` và tự merge khi đủ điều kiện [AGENTS §5](../../AGENTS.md). Với các gói song song, Worker báo số PR, SHA và CI cho người điều phối cập nhật bảng chung.
- Gói `Xong` trên `testing` chưa đồng nghĩa cả task `Done`. Giữ các trạng thái hiện có. Ghi bằng chứng `testing` và `main` riêng trong Handoff và cột Branch / PR của PROGRESS.
- Khi đủ một đợt, Boss Control trình [báo cáo](../../templates/MAIN_PR_REPORT.md) trước khi giao mở PR vào `main`. Kết quả sau merge ghi ở PR tổng hợp và cập nhật trong PR tài liệu tiếp theo.

## Quy tắc cập nhật

- Cập nhật trong cùng PR với code: task file + dòng của task trong `PROGRESS.md`.
- Cập nhật khi task đổi trạng thái, phát sinh blocker, có quyết định mới hoặc có kết quả kiểm chứng mới. Không ghi nhật ký từng thao tác nhỏ: chi tiết đã có trong commit, PR và CI.
- Mục Handoff phải đủ để một phiên AI mới, hoặc một người khác, đọc xong là làm tiếp được mà không cần hỏi lại.
- Không đổi số ID và không tái sử dụng ID. Task bị hủy thì ghi rõ trong Handoff rồi đặt `Done` kèm ghi chú "Cancelled", hoặc xóa task theo quyết định của Owner.
- Trước khi push, chạy `bash scripts/check-progress.sh`. CI job `docs` cũng chạy script này.

## Script kiểm tra những gì

- Tên file đúng dạng `TASK-NNN.md`, và trường `ID` trong file khớp với tên file.
- `Status` là một giá trị hợp lệ.
- Có đủ các mục `## Goal`, `## Acceptance criteria`, `## Verification`, `## Handoff`.
- Task `Done` thì không còn AC nào chưa tick.
- Mỗi task file có đúng một dòng trong `PROGRESS.md` với Status khớp, và ngược lại mỗi dòng trong `PROGRESS.md` đều có task file.
