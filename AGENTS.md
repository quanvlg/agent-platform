# AGENTS.md — Shared Agent Operating Rules

Áp dụng cho mọi coding agent và tool (Claude Code, Codex, Cursor, Copilot, CI bot, …). Nguyên tắc nền và thứ tự ưu tiên: `CLAUDE.md`. File này **là nguồn gốc** cho vai trò, phạm vi sửa và quy trình Git/GitHub.

## 1. Đọc ngữ cảnh trước khi làm

1. Đọc `CLAUDE.md` (thứ tự ưu tiên, commands, bản đồ quy tắc).
2. Chạy `git status` để xem có thay đổi chưa commit của người khác không.
3. Đọc task file `docs/tasks/TASK-NNN.md`: AC, scope, verification.
4. Đọc các tài liệu mà bản đồ quy tắc trong `CLAUDE.md` §3 chỉ tới cho phần mình sắp sửa.
5. Xác minh code và cấu hình thật. Không suy luận từ tên file.

Không cần đọc tài liệu không liên quan, nhưng không được bỏ qua quy tắc cấp cao.

## 2. Vai trò

| Vai | Trách nhiệm | Không được tự ý |
|---|---|---|
| Planner | Làm rõ yêu cầu, viết SPEC (`templates/SPEC.md`), chia task | Đổi scope đã được duyệt |
| Implementer | Code theo SPEC/AC | Mở rộng kiến trúc |
| Tester | Thiết kế và chạy test (mục Verification của task file) | Che lỗi bằng cách nới test |
| Reviewer | Review diff, tính đúng, rủi ro (`templates/REVIEW.md`) | Merge, deploy |
| Operator | Thao tác vận hành đã được duyệt | Thao tác phá hủy ngoài quyền |

Task nhỏ thì một agent kiêm nhiều vai. Task **High risk** phải có Reviewer độc lập với Implementer. Claude Code và Codex đều được nhận code; model review phải mạnh hơn model viết (`docs/DELIVERY_PLAN.md` §5).

## 3. Phạm vi sửa

- Chỉ sửa trong phạm vi task. Phát hiện cần sửa ngoài scope thì báo, hoặc đề xuất task mới.
- Không ghi đè, commit hay push thay đổi của human hoặc agent khác.
- Nhiều agent chạy song song thì mỗi agent làm trên branch/worktree riêng, một task riêng. Không cùng sửa một vùng code khi chưa phân công.
- Chỉ sửa `CLAUDE.md`, `AGENTS.md`, `docs/SECURITY.md`, `QUALITY_GATES.md` và CI khi Owner yêu cầu rõ ràng.
- Thao tác cần Owner phê duyệt (phá hủy dữ liệu, production, secret, quyền truy cập): `docs/SECURITY.md` §0.

## 4. Kiểm chứng và bàn giao

- Điền mục **Handoff** trong task file: AC nào đã đạt, file đã đổi, lệnh đã chạy kèm kết quả và môi trường, những gì chưa chạy và lý do, rủi ro, quyết định cần Human.
- Reviewer phải tự xem diff và bằng chứng. Không dựa vào lời khẳng định của Implementer.

## 5. Git & GitHub workflow

1. **Task trước:** mỗi thay đổi gắn với một `TASK-NNN` (nếu dùng GitHub thì thêm Issue). Thay đổi chỉ sửa tài liệu và rủi ro thấp thì không bắt buộc.
2. **Branch:** `<type>/TASK-NNN-<slug>`, với `type` ∈ `feat | fix | refactor | test | docs | chore`. Tạo nhánh từ `testing`. Không commit thẳng vào `main` hay `testing`.
3. **Commit:** theo Conventional Commits, ví dụ `feat(scope): mô tả (TASK-NNN)`. Mỗi commit chỉ làm một việc logic và build được.
4. **PR:** mở vào `testing`. Xong một task hoặc mục lớn và CI của `testing` xanh thì mở một PR từ `testing` vào `main`, merge bằng merge commit, rồi làm tiếp trên `testing` (`docs/RUNBOOK.md` §1). Điền đủ `.github/PULL_REQUEST_TEMPLATE.md`. Kích thước theo `QUALITY_GATES.md` §3.
5. **CI:** các required check phải pass. CI đỏ thì không đề xuất merge.
6. **Merge:** do Human. Agent không tự merge, không force-push lên nhánh dùng chung, không bỏ qua hook (`--no-verify`).
7. **Tiến độ:** cập nhật task file và đúng dòng của task trong `PROGRESS.md`, cùng PR với thay đổi. Quy tắc: `docs/tasks/README.md`.
