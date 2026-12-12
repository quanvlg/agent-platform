---
description: Tóm tắt tiến độ dự án: milestone, task, blocker, việc tiếp theo
---

1. Chạy `bash scripts/check-progress.sh`. Nếu lỗi thì báo lỗi trước tiên.
2. Đọc `PROGRESS.md` và các task file đang ở trạng thái `In Progress`, `Blocked` hoặc `In Review`.
3. Tóm tắt trong không quá 15 dòng:
   - Milestone hiện tại.
   - Task đang chạy, kèm owner.
   - Blocker và quyết định đang chờ Human.
   - Việc nên làm tiếp: chọn task `Ready` ưu tiên nhất, kèm lý do.
4. Chỉ đọc, không sửa file nào.
