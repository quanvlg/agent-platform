# Engineering Template — Quality-First AI-Assisted Development

Bộ khung dùng chung, trung lập ngôn ngữ, cho các dự án phần mềm có Human và AI agent cùng phân tích, code, test, review và phát hành.

## Mục tiêu

- Đặt tính đúng đắn và khả năng bảo trì lên trên tốc độ tạo code. Chống phình code: YAGNI, diff tối thiểu, giới hạn kích thước PR.
- Kiểm thử nghiêm ngặt: gate theo mức rủi ro, bug phải có test đỏ trước khi sửa, cấm "bẻ" test để CI xanh.
- Human và AI theo dõi tiến độ trên cùng một nguồn trong repo, có script kiểm tra trong CI.
- Human giữ quyền quyết định về scope, kiến trúc, bảo mật, merge và production.

## Cấu trúc

| Đường dẫn | Trách nhiệm |
|---|---|
| `CLAUDE.md` | Hiến chương: thứ tự ưu tiên, **commands**, bản đồ quy tắc, quy trình làm task |
| `AGENTS.md` | Vai trò agent, phạm vi sửa, **Git & GitHub workflow** |
| `TECHNICAL_BASELINE.md` | Chuẩn kỹ thuật: code, config, log/lỗi, I/O, kiến trúc, utils |
| `QUALITY_GATES.md` | Gate theo rủi ro, Definition of Done, kích thước PR, test integrity |
| `PROGRESS.md` | Dashboard tiến độ: milestone, mỗi task một dòng, quyết định, rủi ro |
| `docs/tasks/` | Mỗi task một file (`TASK-NNN.md`), có Handoff giữa các phiên làm việc |
| `docs/PROJECT.md` · `ARCHITECTURE.md` · `DOMAIN.md` · `SECURITY.md` · `TEST_STRATEGY.md` | Tài liệu riêng của dự án (điền ở bước Bootstrap) |
| `docs/SETUP_GUIDE.md` | Hướng dẫn triển khai template cho dự án mới, từng bước |
| `templates/` | Mẫu TASK, SPEC, TEST_PLAN, REVIEW |
| `scripts/setup.sh`, `scripts/setup.ps1` | Tạo dự án mới từ template (macOS/Linux, Windows) |
| `scripts/tests/`, `.github/workflows/template-selftest.yml` | Self-test của repo mẫu cho script setup (macOS, Linux, Windows). Không copy sang dự án mới |
| `scripts/check-progress.sh` | Kiểm tra `PROGRESS.md` có khớp với các task file không (bash thuần) |
| `.github/` | Template Issue/PR và CI (job `docs` + job `quality`) |
| `.claude/commands/` | Slash command: `/start-task`, `/finish-task`, `/review-task`, `/status` |
| `.claude/settings.example.json` | Permission mẫu, chặn các lệnh phá hủy |

Mỗi quy tắc chỉ có **một file gốc**. File gốc của từng chủ đề xem trong bảng ở `CLAUDE.md` §3.

## Bắt đầu

Cách nhanh: `bash scripts/setup.sh ../my-project --name my-project` (Windows: `scripts\setup.ps1 -Target ..\my-project`).

Hướng dẫn đầy đủ: **`docs/SETUP_GUIDE.md`**: tạo repo → cấu hình Claude Code → làm TASK-001 → cấu hình CI và bảo vệ nhánh → làm task đầu tiên.

## Vòng làm việc hằng ngày

```
/status → /start-task TASK-NNN → code + test → /finish-task TASK-NNN → /review-task TASK-NNN (+ bug hunt nếu Medium/High) → PR → Human merge
```

- Human tạo hoặc duyệt task (G0), duyệt plan cho task High risk, review và merge PR.
- AI làm theo `CLAUDE.md` §6 và ghi Handoff vào task file. Nhờ vậy phiên làm việc sau, hoặc agent khác, đọc là làm tiếp được.
- `bash scripts/check-progress.sh` chạy ở local và trong CI để giữ `PROGRESS.md` khớp với các task file.

## Công cụ tùy chọn

**bug-hunter**: skill săn bug theo kiểu đối kháng (Hunter tìm → Skeptic bác bỏ → Referee quyết định). Bắt buộc dùng cho task High risk, khuyến nghị cho Medium. Quy tắc dùng: `docs/TEST_STRATEGY.md` §9.

```bash
npx skills add codexstar69/bug-hunter
```

- Đây là mã của bên thứ ba. Đọc `SKILL.md` của skill và pin version trước khi cài vào dự án.
- Chỉ dùng phần báo cáo phát hiện. Không áp dụng branch auto-fix mà skill tạo ra.

## Nguyên tắc dùng template

- Đây là baseline, không phải danh sách bắt buộc phải tạo đủ mọi thứ. Áp dụng theo quy mô và rủi ro của dự án.
- Quy tắc riêng của dự án được phép bổ sung, nhưng không được làm yếu các yêu cầu về an toàn, chất lượng và phê duyệt.
