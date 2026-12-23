---
description: Review độc lập một task hoặc PR theo templates/REVIEW.md
argument-hint: <TASK-NNN | PR number>
---

Review độc lập: $ARGUMENTS

Đóng vai Reviewer (`AGENTS.md` §2). Không tin vào lời khẳng định của Implementer: tự kiểm tra.

1. Đọc task file (AC, scope, Risk) và toàn bộ diff. Kiểm nhánh đích theo `AGENTS.md` §5. Với PR vào `main`, kiểm báo cáo, bằng chứng duyệt trước khi mở, agent được giao và cả hai SHA hiện tại. Sai lệch thì báo Blocked.
2. Kiểm tra theo `templates/REVIEW.md`: scope, tính đúng, khả năng bảo trì, chống phình code (`CLAUDE.md` §5), bảo mật, vận hành.
3. Kiểm tra test integrity (`QUALITY_GATES.md` §4): test có kiểm tra hành vi quan sát được không; có test nào bị skip hoặc nới không; có mock chính hành vi cần kiểm không.
4. Tự chạy lại các lệnh kiểm chứng chính (`CLAUDE.md` §2) và so kết quả với Handoff.
5. Task Medium/High: chạy bug-hunter trên diff theo `docs/TEST_STRATEGY.md` §9 (chỉ dùng báo cáo, không áp dụng auto-fix). Tự xác minh lại từng phát hiện, rồi đưa những phát hiện đã xác nhận vào bảng Findings. Nếu chưa cài skill, ghi rõ "chưa chạy bug hunt". Với task High, ghi kèm việc này cần Owner chấp nhận.
6. Xuất kết quả theo định dạng của `templates/REVIEW.md`: bảng Findings (Severity, bằng chứng `file:line`, hành động cần làm) và Decision. Chỉ báo những vấn đề có bằng chứng.
