---
description: Tóm tắt tiến độ dự án: milestone, task, blocker, việc tiếp theo
---

1. Chạy `bash scripts/check-progress.sh`. Nếu lỗi thì báo lỗi trước tiên.
2. Đọc `docs/DELIVERY_PLAN.md` §3, §6–8, `PROGRESS.md` và các task file đang ở trạng thái `In Progress`, `Blocked` hoặc `In Review`.
3. Tóm tắt trong không quá 15 dòng:
   - Milestone hiện tại.
   - Task đang chạy, kèm owner.
   - Phần đã vào `testing`, phần đã vào `main`, bằng chứng PR và CI nếu có. Nêu rõ dữ liệu chưa xác minh.
   - Blocker, đợt cần `/prepare-main-pr` và quyết định chờ Owner hoặc Boss Control.
   - Việc nên làm tiếp: chỉ chọn File Ready có tiền nhiệm Done và đủ tài nguyên theo §3. Nêu máy, OS test, agent, model và việc chạy song song an toàn. Nếu chưa có việc đủ điều kiện, báo điều cần mở khóa.
4. Chỉ đọc, không sửa file nào.
