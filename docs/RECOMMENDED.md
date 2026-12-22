# Skill và plugin khuyên dùng

Danh sách cho agent phát triển repo này, cập nhật ngày 2026-12-22. Nguyên tắc: chỉ bật thứ dùng thường xuyên, vì mô tả skill và hook được nạp vào mọi phiên.

## Có sẵn khi mở repo

| Công cụ | Agent | Dùng khi |
|---|---|---|
| `/start-task`, `/finish-task`, `/review-task`, `/status` | Claude Code | Nhận, kết thúc, review task và xem tiến độ |
| Skill `check` | Claude Code | Sau mỗi thay đổi. Chạy mọi kiểm tra song song, chỉ in phần lỗi |
| `bash scripts/check.sh` | Codex và người | Như skill `check` |
| `/code-review` | Claude Code (tích hợp sẵn) | Review diff hoặc PR |

Codex đọc `AGENTS.md`. Khi cần quy trình task, bảo Codex làm theo file tương ứng trong `.claude/commands/`.

## Cài thêm

| Công cụ | Cách cài | Dùng khi |
|---|---|---|
| Plugin `session-report` | `claude plugin install session-report@claude-plugins-official --scope project`, một lần cho mỗi bản clone | Xem token tốn vào phiên, skill hay prompt nào. Báo cáo chứa nội dung prompt nên đã nằm trong `.gitignore` |
| ShellCheck, actionlint, zizmor | `brew install shellcheck actionlint zizmor` | Lint trên máy. Thiếu thì `check` báo SKIP và CI chạy thay |
| Skill `bug-hunter` | `npx skills add codexstar69/bug-hunter` | Bắt buộc với task High, theo [TEST_STRATEGY §9](TEST_STRATEGY.md). Mã của bên thứ ba: đọc `SKILL.md` và ghim phiên bản trước khi cài |

## Tắt trong repo này

Đặt ở `.claude/settings.json`, không ảnh hưởng dự án khác. Muốn bật lại cho riêng mình thì đặt `true` trong `.claude/settings.local.json`.

| Plugin | Lý do |
|---|---|
| `ecc` | 328 skill, 99 lệnh, 72 agent (bản 2.2.3), hầu hết cho ngôn ngữ và lĩnh vực repo không dùng |
| `superpowers` | Nạp hướng dẫn vào mỗi phiên, trùng quy trình trong `CLAUDE.md` §6 |
| `code-review` | Mở nhiều agent cho mỗi PR, trùng `/code-review` có sẵn |

Không khuyên dùng `security-guidance`: mặc định gọi Opus để review sau mỗi lượt và mỗi commit.
