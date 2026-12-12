# Hướng dẫn triển khai Engineering Template

Tài liệu này hướng dẫn đưa repo mẫu vào một dự án mới. Làm lần lượt từng bước; bước nào ghi "tùy chọn" thì có thể bỏ qua.

## Cách nhanh: dùng script

Script làm tự động các bước 1–3 dưới đây (riêng mục "Kiểm tra trong Claude Code" ở bước 2 vẫn tự làm) và cuối cùng chạy `check-progress`. Từ bước 4 trở đi cần bạn quyết định, nên vẫn làm theo hướng dẫn bên dưới.

**macOS / Linux**
```bash
bash engineering-template/scripts/setup.sh ../my-project --name my-project
```

**Windows** (PowerShell; nên cài Git for Windows để có `bash` chạy `check-progress`)
```powershell
powershell -ExecutionPolicy Bypass -File engineering-template\scripts\setup.ps1 -Target ..\my-project -Name my-project
```

| Tùy chọn (sh / ps1) | Tác dụng |
|---|---|
| `--name` / `-Name` | Ghi tên dự án vào `PROGRESS.md` và `docs/PROJECT.md` (mặc định là tên thư mục) |
| `--github private\|public` / `-GitHub Private\|Public` | Tạo repo GitHub bằng `gh` rồi push. Script hỏi xác nhận trước khi làm |
| `--bug-hunter` / `-BugHunter` | Cài skill bug-hunter (mục 3) |
| `--existing` / `-Existing` | Thêm template vào thư mục **đã có file**. Chỉ copy file chưa có; có file trùng tên thì dừng và liệt kê, không ghi gì. File có sẵn không được commit (bạn tự review rồi commit). Thư mục đã là git repo thì không init, không commit |
| `--no-git` / `-NoGit` | Không chạy `git init` / commit |
| `--dry-run` / `-DryRun` | Chỉ in ra các bước sẽ làm, không ghi gì |
| `--yes` / `-Yes` | Không hỏi xác nhận |

Một số điểm cần biết:
- Script **từ chối** nếu thư mục đích đã có file, trừ khi dùng `--existing`. Kể cả khi dùng `--existing`, script cũng không bao giờ ghi đè file nào.
- Script không dùng sudo và không cài phần mềm hệ thống.
- Các file chỉ dành cho repo mẫu (`scripts/setup.*`, `scripts/tests/`, `.github/workflows/template-selftest.yml`) không được copy sang dự án mới.

## 0. Chuẩn bị

| Công cụ | Dùng để | Bắt buộc |
|---|---|---|
| `git`, `bash` | Quản lý mã nguồn, chạy `scripts/check-progress.sh` | Có |
| Claude Code | AI agent làm việc theo `CLAUDE.md` và các slash command | Có |
| Tài khoản GitHub | Issue, PR, CI | Khuyến nghị |
| `gh` CLI | Tạo repo và PR từ terminal | Tùy chọn |
| Node.js (`npx`) | Cài skill bug-hunter | Tùy chọn |

## 1. Tạo repo dự án từ template

```bash
# Copy template sang thư mục dự án mới (bỏ file rác của macOS)
rsync -a --exclude '.DS_Store' engineering-template/ my-project/
cd my-project

git init
git add .
git commit -m "chore: init from engineering-template"
```

Nếu dùng GitHub (tùy chọn):

```bash
gh repo create my-project --private --source . --push
```

> Mẹo: đánh dấu repo `engineering-template` trên GitHub là **Template repository** (Settings → General). Từ đó, mỗi dự án mới chỉ cần bấm "Use this template".

## 2. Cấu hình Claude Code

1. Bật permission mẫu: Claude Code chỉ đọc file tên `.claude/settings.json`, nên phải đổi tên file mẫu thì quy tắc mới có hiệu lực.
   ```bash
   mv .claude/settings.example.json .claude/settings.json
   ```
   Nếu dự án đã có `.claude/settings.json`, chép các mục `deny`/`ask` từ file mẫu sang file đang có.
2. Mở Claude Code tại thư mục dự án và gõ `/`. Kiểm tra trong danh sách có đủ `/start-task`, `/finish-task`, `/review-task`, `/status`.
3. Chạy `/status`. Kết quả mong đợi: script kiểm tra báo OK, có 1 task (TASK-001), milestone M0.

## 3. Cài bug-hunter (tùy chọn, khuyến nghị)

```bash
npx skills add codexstar69/bug-hunter
```

- Đọc `SKILL.md` của skill trước khi dùng, và ghi lại version đã cài vào `PROGRESS.md` §4 (Decisions).
- Cách dùng và các giới hạn xem `docs/TEST_STRATEGY.md` §9. Chỉ dùng phần báo cáo, không nhận code sửa tự động.

## 4. Bootstrap dự án (TASK-001)

Mục đích: thay các chỗ `[TBD]` bằng thông tin thật của dự án. Chưa xong bước này thì chưa viết code.

1. Trong Claude Code, chạy `/start-task TASK-001`.
2. Trả lời các câu hỏi Claude đưa ra. Câu hỏi lấy từ phần *Open questions* trong các file `docs/*`. Chưa biết thì cứ nói chưa biết; Claude sẽ để nguyên `[TBD]`, không tự điền.
3. Kết quả cần có:

| File | Nội dung phải có |
|---|---|
| `docs/PROJECT.md` | Tên dự án, Owner, bài toán, phạm vi In/Out, MVP |
| `docs/ARCHITECTURE.md` | Stack đã chọn + ADR-001 được bạn duyệt |
| `docs/SECURITY.md` | Loại dữ liệu, mức nhạy cảm, yêu cầu pháp lý |
| `docs/DOMAIN.md` | Thuật ngữ và quy tắc nghiệp vụ đầu tiên (có thể làm dần) |
| `CLAUDE.md` §2 | Lệnh install/lint/test/build đã chạy thử được; lệnh nào không dùng ghi `N/A` |

4. Rà xem còn chỗ nào `[TBD]`:
   ```bash
   grep -rn "\[TBD" --include="*.md" .
   ```
   Chỗ nào chưa chốt được thì phải có lý do và người chịu trách nhiệm.
5. Chạy `/finish-task TASK-001`. Bạn review lại rồi tự đặt TASK-001 sang `Done`, ở cả task file và `PROGRESS.md`.

## 5. Cấu hình CI và bảo vệ nhánh

1. Mở `.github/workflows/ci.yml`. Trong job `quality`, thay bước `Not configured` bằng:
   - bước cài runtime của stack (setup-node, setup-python, …);
   - các lệnh trong `CLAUDE.md` §2, theo thứ tự lint → typecheck → test → build.

   Job này **cố ý báo lỗi** cho tới khi bạn sửa, để CI không bao giờ xanh khi chưa thực sự kiểm tra gì.
2. Push lên GitHub, mở một PR thử. Hai job `docs` và `quality` đều phải xanh.
3. Trên GitHub, vào Settings → Branches (hoặc Rules) và tạo rule cho nhánh mặc định:
   - Bắt buộc merge qua Pull Request, có ít nhất 1 người duyệt.
   - Required status checks: `docs` và `quality`.
   - Chặn force-push và chặn xóa nhánh.

## 6. Task tính năng đầu tiên

1. `/start-task <mô tả tính năng>`. Claude tạo `TASK-002` và thêm một dòng vào `PROGRESS.md`.
2. Bạn duyệt gate G0: Goal, Scope, AC và mức Risk. Task High risk thì duyệt thêm kế hoạch.
3. Claude code và viết test (với bug: test phải đỏ trước khi sửa), rồi chạy `/finish-task TASK-002`.
4. `/review-task TASK-002` để review độc lập (task Medium/High có thêm bug hunt).
5. Bạn yêu cầu Claude commit và tạo PR, đọc review, rồi tự merge.

## 7. Phân vai hằng ngày

| Việc | Human (Owner) | AI agent |
|---|---|---|
| Tạo, ưu tiên task | Quyết định | Đề xuất, soạn task file |
| Duyệt G0 / kế hoạch High risk | Duyệt | Trình bày |
| Code + test | Review | Thực hiện theo `CLAUDE.md` |
| Cập nhật tiến độ | Kiểm tra | Cập nhật task file + `PROGRESS.md` |
| Đặt `Done`, merge, deploy | **Chỉ Human** | Không được làm |
| Thao tác rủi ro (`docs/SECURITY.md` §0) | Phê duyệt từng lần | Nêu rủi ro, ghi lại phê duyệt |

Đầu mỗi phiên làm việc chạy `/status`. Cuối phiên luôn dùng `/finish-task`, để phiên sau (người hay AI) đọc Handoff là làm tiếp được.

## 8. Checklist triển khai hoàn tất

- [ ] Repo đã tạo, đã có commit đầu tiên.
- [ ] Đã đổi tên `.claude/settings.json`; gõ `/` thấy đủ 4 slash command.
- [ ] TASK-001 ở trạng thái `Done`; `CLAUDE.md` §2 đã có lệnh thật.
- [ ] Job `quality` trong CI chạy lệnh thật và xanh; job `docs` xanh.
- [ ] Đã bật bảo vệ nhánh mặc định với required checks.
- [ ] (Tùy chọn) Đã cài bug-hunter và ghi version vào `PROGRESS.md`.
- [ ] Đã tạo TASK-002 cho tính năng đầu tiên.

## 9. Xử lý sự cố thường gặp

| Hiện tượng | Nguyên nhân / cách xử lý |
|---|---|
| `check-progress: … Status lệch` | Status trong task file và trong `PROGRESS.md` khác nhau. Sửa cho hai bên giống nhau |
| `… chưa có dòng trong bảng Tasks` | Đã tạo task file nhưng chưa thêm dòng vào `PROGRESS.md` §3 |
| `… thiếu mục '## …'` | Task file không tạo từ `templates/TASK.md`, hoặc đã đổi tên tiêu đề. Khôi phục đúng tiêu đề |
| `… Status Done nhưng còn acceptance criteria chưa tick` | Còn AC chưa đạt. Hoàn thành AC đó, hoặc được Owner chấp nhận ngoại lệ (ghi vào Handoff) rồi mới đặt Done |
| CI job `quality` báo "chưa được cấu hình" | Chưa làm bước 5.1 |
| Gõ `/` không thấy slash command | Claude Code không được mở tại thư mục gốc của repo, hoặc thiếu thư mục `.claude/commands/` |
| Claude cứ hỏi lại thay vì tự điền | Đúng thiết kế (zero fabrication). Cung cấp thông tin, hoặc xác nhận cứ để `[TBD]` |

## 10. Tùy biến

- Các ngưỡng (kích thước PR, mức rủi ro, coverage) chỉnh trong `QUALITY_GATES.md`, và ghi lại quyết định vào `PROGRESS.md` §4.
- Phần không dùng đến (ví dụ `docs/DOMAIN.md` cho một tool nhỏ) thì ghi `N/A` hoặc xóa. Không cần lấp cho đủ.
- Không nới các quy tắc test integrity (`QUALITY_GATES.md` §4) và các thao tác cần phê duyệt (`docs/SECURITY.md` §0) nếu bạn, với tư cách Owner, chưa quyết định rõ ràng.
