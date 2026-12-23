---
description: Kết thúc task: chạy kiểm chứng, điền Handoff, cập nhật tiến độ, soạn mô tả PR
argument-hint: <TASK-NNN>
---

Kết thúc task: $ARGUMENTS

1. Đọc `docs/tasks/$ARGUMENTS.md` và `QUALITY_GATES.md` §2–§4.
2. Chạy các lệnh kiểm chứng trong `CLAUDE.md` §2 mà task này cần. Ghi lại lệnh thật và kết quả thật. Lệnh nào không chạy được thì ghi lý do. Không tuyên bố pass khi chưa chạy.
3. Xem lại toàn bộ diff (`git diff` so với nhánh gốc): có thay đổi ngoài scope, dead code, debug artifact, secret, hay test bị nới không. Gặp vấn đề nào thì sửa hoặc báo.
4. Tick những AC đã đạt **và có bằng chứng**. Điền đầy đủ mục Handoff.
5. Nếu bị chặn, ghi lý do và đặt `Blocked`. Với gói song song, chỉ điền báo cáo gói và báo người điều phối cập nhật trạng thái chung theo WORKER_GUIDE §4.
6. Chạy `bash scripts/check-progress.sh` và sửa cho tới khi pass.
7. Soạn PR vào `testing` theo `.github/PULL_REQUEST_TEMPLATE.md`. Chỉ commit, push hoặc tạo PR khi được giao. Khi đã mở PR và điền Handoff cho task, cập nhật `In Review` trong task và `PROGRESS.md` cùng PR, chạy lại bước 6 trước khi push. Không tự đặt `Done` khi còn cần Human duyệt.
8. Worker tự merge PR của mình khi đủ điều kiện AGENTS §5, kiểm CI sau merge và báo người điều phối.
9. Nếu đủ một đợt, báo Boss Control dùng `/prepare-main-pr`. Không mở PR vào `main` trong lệnh này.
