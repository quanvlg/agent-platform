# AGENTS.md — Shared Agent Operating Rules

Áp dụng cho mọi coding agent và tool (Claude Code, Codex, Cursor, Copilot, CI bot, …). Nguyên tắc nền và thứ tự ưu tiên: `CLAUDE.md`. File này **là nguồn gốc** cho vai trò, phạm vi sửa và quy trình Git/GitHub.

> **Yêu cầu của Owner ngày 23/12/2026 · TASK-020**
>
> Áp dụng [§5](#5-git--github-workflow) cho cả nhánh đang làm và nhánh mới của `agent-platform`. Worker mở PR vào `testing` và tự merge PR của mình khi đủ kiểm chứng, review và CI xanh. Trước khi mở PR từ `testing` vào `main`, trình [báo cáo](templates/MAIN_PR_REPORT.md) để Owner hoặc Boss Control được ủy quyền duyệt hai SHA và giao agent mở, theo dõi và merge. Chỉ dẫn này thay thế hướng dẫn merge cũ trên các nhánh công việc.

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
| Owner | Quyết định cuối cùng, chỉ định Boss Control và phạm vi ủy quyền | — |
| Boss Control | Điều phối Worker, tổng hợp báo cáo, duyệt đợt và giao agent trong phạm vi Owner ủy quyền | Thay Owner duyệt việc ở SECURITY §0 |
| Worker | Thực hiện gói và merge PR của mình vào `testing` theo §5 | Đưa thay đổi vào `main` với tư cách Worker |
| Agent phụ trách PR vào main | Mở PR, kiểm tra, merge và báo kết quả cho đợt được giao | Tự duyệt đợt hoặc thay đổi phạm vi |
| Planner | Làm rõ yêu cầu, viết SPEC (`templates/SPEC.md`), chia task | Đổi scope đã được duyệt |
| Implementer | Code theo SPEC/AC | Mở rộng kiến trúc |
| Tester | Thiết kế và chạy test (mục Verification của task file) | Che lỗi bằng cách nới test |
| Reviewer | Review diff, tính đúng, rủi ro (`templates/REVIEW.md`) | Merge, deploy |
| Operator | Thao tác vận hành đã được duyệt | Thao tác phá hủy ngoài quyền |

Boss Control là vai trò điều phối do Owner chỉ định, khác với model Boss viết SPEC trên repo sản phẩm. Khi chưa rõ ủy quyền, chuyển quyết định cho Owner.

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
4. **PR công việc → `testing`**. Worker được tự merge PR của mình sau khi hoàn tất Handoff hoặc báo cáo gói, review và các gate theo rủi ro. Khi cần review độc lập, Worker không được tự thay Reviewer.
5. **Đề xuất đợt vào `main`**. Khi một chức năng, nhóm task hoặc milestone đủ bằng chứng, Boss Control trình [báo cáo toàn bộ đợt](templates/MAIN_PR_REPORT.md) cho Owner. Owner hoặc Boss Control được ủy quyền duyệt rõ hai SHA và giao một agent trước khi mở PR, kể cả PR nháp. Thiếu quyết định thì dừng ở báo cáo.
6. **PR `testing` → `main`**. Chỉ agent được giao cho đợt đó mở, theo dõi và merge bằng **merge commit**. Không đi thẳng từ nhánh công việc vào `main`. Nếu một trong hai SHA đổi, dừng và trình duyệt lại. Kiểm tra sau merge và đồng bộ theo [RUNBOOK §1](docs/RUNBOOK.md).
7. **Cả hai loại PR**. Dùng mẫu PR và [QUALITY_GATES §3](QUALITY_GATES.md). Chờ mọi check bắt buộc xanh trên phiên bản cuối. Không bypass, force-push nhánh chung hay bỏ qua hook. Quyền merge không bao gồm quyền triển khai hoặc thay đổi quyền truy cập.
8. **Tiến độ**. Cập nhật Handoff và đúng dòng task trong `PROGRESS.md` cùng PR. Với gói song song, Worker ghi báo cáo gói, người điều phối cập nhật trạng thái chung theo [quy tắc task](docs/tasks/README.md).

Quy trình này chỉ áp dụng cho `agent-platform`. Repo sản phẩm giữ quy trình duyệt SPEC và merge của Human.
