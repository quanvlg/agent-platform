---
description: Kết thúc task: chạy kiểm chứng, điền Handoff, cập nhật tiến độ, soạn mô tả PR
argument-hint: <TASK-NNN>
---

Kết thúc task: $ARGUMENTS

1. Đọc `docs/tasks/$ARGUMENTS.md` và `QUALITY_GATES.md` §2–§4.
2. Chạy các lệnh kiểm chứng trong `CLAUDE.md` §2 mà task này cần. Ghi lại lệnh thật và kết quả thật. Lệnh nào không chạy được thì ghi lý do. Không tuyên bố pass khi chưa chạy.
3. Xem lại toàn bộ diff (`git diff` so với nhánh gốc): có thay đổi ngoài scope, dead code, debug artifact, secret, hay test bị nới không. Gặp vấn đề nào thì sửa hoặc báo.
4. Tick những AC đã đạt **và có bằng chứng**. Điền đầy đủ mục Handoff.
5. Đặt Status: `In Review` nếu đã sẵn sàng review; `Blocked` nếu bị chặn, ghi lý do. Không tự đặt `Done` khi task còn cần Human duyệt. Cập nhật dòng tương ứng trong `PROGRESS.md`.
6. Chạy `bash scripts/check-progress.sh` và sửa cho tới khi pass.
7. Soạn mô tả PR theo `.github/PULL_REQUEST_TEMPLATE.md`. Chỉ commit, push hoặc tạo PR khi Owner yêu cầu. Không merge.
