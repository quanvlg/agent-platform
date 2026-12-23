---
description: Lập báo cáo toàn bộ thay đổi từ testing trước khi xin duyệt vào main
---

1. Đọc `AGENTS.md` §5, `QUALITY_GATES.md` §3 và `docs/RUNBOOK.md` §1.2. Chỉ áp dụng cho repo platform.
2. Lấy hai SHA mới nhất theo runbook. Xem toàn bộ diff, lịch sử PR và trạng thái CI. Nêu rõ dữ liệu thiếu hoặc lỗi. Nếu không có thay đổi, báo không có đợt cần trình.
3. Đối chiếu với task, Handoff và bằng chứng review, kiểm thử. Nêu tính năng đã hoàn thiện, nâng cấp, sửa lỗi và ảnh hưởng quan sát được. Tách việc còn tồn và PR chưa merge.
4. Xuất báo cáo theo `templates/MAIN_PR_REPORT.md` trong phiên điều phối cho Owner và Boss Control. Ghi “Chưa sẵn sàng” nếu còn blocker hoặc thiếu bằng chứng. Nếu đạt, xin quyết định và phân công cho đúng hai SHA.
5. Dừng ở báo cáo. Không sửa file, tự ghi phê duyệt, tạo PR, push hoặc merge. Agent được giao xử lý riêng theo RUNBOOK §1.3.
