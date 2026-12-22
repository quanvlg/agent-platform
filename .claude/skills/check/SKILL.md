---
name: check
description: Chạy mọi kiểm tra của repo (tiến độ, bats, lint) song song và chỉ in phần lỗi. Dùng sau khi sửa script, workflow, test hoặc tài liệu, và trước khi ghi Handoff.
---

1. Chạy `bash scripts/check.sh`. Khi đang sửa một phần, chạy riêng file test đó trước (CLAUDE.md §2).
2. `FAIL`: đọc phần log in ra, sửa nguyên nhân rồi chạy lại. Không nới test.
3. `SKIP`: công cụ chưa có trên máy. Ghi vào Handoff là chưa chạy, không ghi là đạt; CI sẽ chạy phần này.
