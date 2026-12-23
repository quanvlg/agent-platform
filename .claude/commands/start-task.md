---
description: Bắt đầu một task: đọc ngữ cảnh, tạo hoặc nhận task file, lập kế hoạch trước khi sửa code
argument-hint: <TASK-NNN | mô tả task mới>
---

Bắt đầu task: $ARGUMENTS

1. Chạy `git status` và `git branch --show-current`. Nếu có thay đổi chưa commit không thuộc task này: dừng và báo.
2. Nếu đối số là `TASK-NNN`: đọc `docs/tasks/TASK-NNN.md`. Nếu là mô tả task mới: tạo task file từ `templates/TASK.md` với ID kế tiếp theo `docs/tasks/README.md` (giữ ID Draft nếu có, đồng bộ DELIVERY_PLAN), rồi thêm dòng tương ứng vào `PROGRESS.md` §3.
3. Đọc các tài liệu liên quan theo bản đồ quy tắc trong `CLAUDE.md` §3. Xác minh code và cấu hình thật bằng cách đọc file. Không suy luận.
4. Đọc `docs/DELIVERY_PLAN.md` §3 và §6–8. Đối chiếu metadata với task, tiền nhiệm Done, môi trường code/test, quyền dữ liệu, agent, model và xung đột với task đang chạy. Nếu thiếu điều kiện bắt buộc, báo blocker và dừng trước khi nhận việc. Với bootstrap lần đầu, dùng phiên hiện tại để lập kế hoạch. Kiểm tra gate G0: Goal, Scope, AC kiểm chứng được, Risk. Nếu còn thiếu: liệt kê câu hỏi cho Owner và dừng ở đây.
5. Nếu Risk là High: dùng plan mode, trình kế hoạch và chờ Owner duyệt.
6. Lấy `origin/testing` mới nhất làm nhánh gốc cho công việc trên platform. Đề xuất tên branch `<type>/TASK-NNN-<slug>`; chỉ tạo branch khi Owner đồng ý. Khi đã có owner và branch, đặt In Progress ở task và PROGRESS, đồng thời ghi agent, model và reasoning đang dùng vào task và DELIVERY_PLAN §6.
7. Trình bày kế hoạch ngắn: file/module sẽ sửa, test sẽ viết (bug: viết test đỏ trước), lệnh kiểm chứng từ `CLAUDE.md` §2. Chưa sửa code khi kế hoạch chưa được xác nhận, trừ task Low risk.
