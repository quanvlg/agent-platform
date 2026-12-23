# Bàn giao: chuyển dev `quanvlg/agent-platform` sang Windows

Ngày 2026-12-23. Người đọc: Owner, và phiên Claude mới trên máy Windows.

Mọi nhánh việc đã có trên GitHub, nên chỉ cần clone. Nhánh `docs/ban-giao-windows` chỉ để đọc bàn giao, **không merge vào `testing`**.

| File | Nội dung |
|---|---|
| `BAN-GIAO.md` | File này: cài máy, trạng thái, việc kế tiếp |
| `phien/*.md`, `phien/*-scripts/` | Bàn giao chi tiết và script tạm của ba phiên. Câu "chưa push", "chỉ có trên máy cũ" hay "cần git bundle" trong đó đã cũ |

## 1. Cài máy Windows

**Dùng WSL2 với Ubuntu 24.04.** Script của repo là Bash, một số test cần `/proc`, và CI chạy đúng `ubuntu-24.04`. Git Bash hay PowerShell thuần không chạy đủ. Lợi thêm so với Mac: chạy được cả các ca trước giờ bị bỏ qua vì cần Linux.

### 1.1 WSL

PowerShell quyền Administrator, xong thì khởi động lại máy:

```powershell
wsl --install -d Ubuntu-24.04
```

Từ đây trở đi mọi lệnh chạy **trong Ubuntu**. Đặt repo ở `~/workspace`, **không** đặt ở `/mnt/c/...`: ở đó quyền file, symlink và phân biệt hoa thường không giống Linux, test sẽ sai, và chạy chậm.

### 1.2 Công cụ

| Công cụ | Phiên bản | Ghi chú |
|---|---|---|
| git, jq, python3, shellcheck, unzip | bản của Ubuntu 24.04 | `sudo apt update && sudo apt install -y git jq python3 shellcheck unzip curl` |
| Node.js | 26.14.0 | Theo `bootstrap/product/.tool-versions`. Bats chạy qua `npx`, không cài riêng |
| uv | 0.13.13 | Cho mẫu Python |
| Python cho mẫu | 3.14.10 | `uv python install 3.14.10`; không thay python3 của hệ thống |
| gh | bản mới từ kho chính thức của GitHub CLI | Mac dùng 2.106.0; bản trong apt mặc định cũ hơn |
| actionlint | 1.7.12 | Đúng bản CI. Tải file chạy ở trang release của `rhysd/actionlint` |
| zizmor | 1.33.1 | Đúng bản CI: `uv tool install zizmor==1.33.1` |
| Claude Code | Mac dùng 2.1.355 | Cài **trong WSL**, không phải bản Windows |
| VS Code | mới nhất | Cài trên Windows, thêm extension **WSL**, mở repo bằng `code .` từ Ubuntu |
| Tailscale | mới nhất | Cài trên Windows, đăng nhập cùng tailnet |

Máy Mac chưa có shellcheck, actionlint và zizmor, nên trên Mac `check.sh` báo SKIP ba mục đó. Cài đủ trên Windows thì kiểm được như CI.

### 1.3 Git và GitHub

```sh
git config --global user.name  "<tên của bạn>"
git config --global user.email "<email commit của bạn>"
git config --global core.autocrlf false
gh auth login          # đăng nhập tài khoản quanvlg, có quyền admin repo thử
gh auth setup-git
```

`core.autocrlf` phải là `false`: CRLF làm script Bash hỏng. `.gitattributes` chỉ ép LF cho `*.sh`. Kiểm sau khi clone: `git ls-files --eol | grep w/crlf` chỉ được có file `*.ps1`.

### 1.4 Lấy code

```sh
mkdir -p ~/workspace && cd ~/workspace
gh repo clone quanvlg/agent-platform && cd agent-platform
echo '/target/' >> .git/info/exclude
git worktree add target/ban-giao docs/ban-giao-windows
```

Mở worktree cho một nhánh việc, luôn nằm trong `target/<tên job>`:

```sh
git worktree add target/t7w8 fix/TASK-007-w8-janitor
```

### 1.5 Kiểm máy đã dùng được

```sh
git switch testing
bash scripts/check.sh
CI=1 LC_ALL=C npx --yes bats@1.13.0 tests/ai/isolation.bats tests/ai/verify.bats
```

Mọi dòng phải là `PASS`, không có `SKIP`. **Chưa ai chạy bước này trên Windows/WSL2**; lần đầu có lỗi thì xem mục "Windows" trong `phien/*.md`.

### 1.6 Claude Code

Đặt trong WSL, ở `~/.claude/`:

- **`CLAUDE.md`**: chép từ máy Mac. Bỏ dòng `@RTK.md` nếu không cài `rtk`.
- **`settings.json`: tạo mới, không chép nguyên.** File trên Mac có hook, thanh trạng thái và đường dẫn riêng của máy. Các mục đáng đặt lại:
  - `model`: `opus`.
  - `env.ANTHROPIC_BASE_URL`: chỉ khi muốn đi qua gateway như trên Mac. Tự điền địa chỉ và khoá, không gửi qua chat, không commit. Không đặt thì đăng nhập Claude bình thường.
- **Không chép** các file `settings-combo*.json`, `~/.ssh`, `~/.agent-env*`, `~/.config/agent-*`. Tạo khoá mới cho máy mới.
- Plugin: repo đã tự tắt `ecc`, `superpowers`, `code-review`, nên không cần cài để làm repo này. Repo có bật `session-report`:
  `claude plugin install session-report@claude-plugins-official --scope project`.
- Skill `bug-hunter` là bắt buộc với task mức High nếu không có Owner chấp nhận làm thủ công; xem `docs/RECOMMENDED.md`.
- Quyền và lệnh của dự án (`.claude/settings.json`, `/start-task`, `/finish-task`, `/review-task`, `/status`) đã nằm trong repo.

### 1.7 Tailscale và OmniRoute

Bảy secret nằm ở GitHub (`quanvlg/test_multi_agents`), **không phải đặt lại** khi đổi máy.

OmniRoute chỉ cần tới được từ CI qua tailnet. Nếu nó đang chạy trên máy Mac thì máy đó **vẫn phải bật** khi có task; tôi chưa biết nó chạy ở máy nào.

Thử key từ WSL. Chạy khối đầu, dán địa chỉ, Enter, dán key, Enter:

```sh
read -rs BASE_URL; read -rs KEY
```

```sh
curl -s -o /dev/null -w '%{http_code}\n' "$BASE_URL/v1/messages" \
  -H "Authorization: Bearer $KEY" -H 'anthropic-version: 2023-06-01' \
  -H 'content-type: application/json' \
  -d '{"model":"claude-sonnet-5-6","max_tokens":1,"messages":[{"role":"user","content":"hi"}]}'
unset BASE_URL KEY
```

Cần `200`; `401` là key sai. Không phân giải được tên máy tailnet trong WSL thì thử lệnh tương tự trong PowerShell, vì Tailscale cài trên Windows.

## 2. Trạng thái dự án

Mục tiêu MVP: 13 task (TASK-001 đến 012 và 014). **Done 3/13**: 001, 004, 005. TASK-020 (quy trình PR) cũng Done nhưng không tính vào 13.

- `testing` = `19569ec` (đã có #49–#54, #59, #60). `main` = `c460150`.
- Repo thử: `check_setup.sh quanvlg/test_multi_agents` PASS cả 7 mục, chạy lại lúc viết file này. `AI_ENABLED=false`. Chưa có 5 nhãn `ai:*`. Script chỉ biết secret có mặt, chưa biết giá trị đúng.
- **Chưa có lần nào chạy với GitHub App hay model thật.**

### Quy tắc merge mới (TASK-020, `AGENTS.md` §5)

- PR công việc vào `testing`: Worker được tự merge PR của mình khi đủ review, Handoff và CI xanh.
- `testing` → `main`: phải có báo cáo cả đợt và Owner duyệt đúng hai SHA trước khi mở PR.

Trong `phien/*.md` còn lời dặn cũ "không push, không merge". Lời dặn đó có trước TASK-020. Owner chưa nói lời dặn nào còn hiệu lực: **hỏi Owner trước lần merge đầu tiên**.

### PR đang mở, CI xanh, không xung đột

Merge vào `testing` theo thứ tự này, bằng merge commit; #58 tách từ #56 nên phải sau #56:

| PR | SHA | Nội dung |
|---|---|---|
| #55 | `f1f9859` | Trạng thái TASK-007, kết quả workflow dò |
| #56 | `9debb3a` | Kiểm cách ly với công cụ thật (TASK-010) |
| #57 | `c265f01` | Comment khi huỷ run (TASK-007) |
| #58 | `b9577ce` | Không gọi lại model khi bị giới hạn lượt (TASK-008) |

### Nhánh đã push, chưa mở PR

| Nhánh | SHA | Nội dung | Trạng thái |
|---|---|---|---|
| `fix/TASK-011-patch-content` | `8b72070` | Siết bộ kiểm patch (TASK-011) | **Rà chưa đạt**, một lỗi vừa: U+FE0E/FE0F được nhận ở mọi chỗ nên tạo được tên biến giả (`ok` và `ok`+U+FE0F). Sửa: chỉ nhận ngay sau emoji hoặc trong keycap. Chi tiết: `phien/f31908.md` mục 3 |
| `fix/TASK-007-w8-janitor` | `83c9f0b` | Dọn khoá mồ côi, W007-8 (TASK-007) | Code và báo cáo xong, **chưa rà độc lập**. Không cần tách commit đổi test: lý do đã có trong Handoff |
| `fix/TASK-006-w5-files` | `8293f75` | Bộ chấm test chấp nhận (TASK-006) | Reviewer độc lập kết luận đạt ở `b34f1ac`, trên macOS. Thiếu CI Linux và phần bổ sung tài liệu ở `phien/54c9d8.md` mục 5 |
| `fix/TASK-011-tools-path` | `11e65fe` | Sửa ca thử vùng cấm `tools/**` (TASK-011) | Đã rà đạt. Sẵn sàng mở PR |
| `fix/TASK-008-gate-reconcile` | `f1dcd68` | Báo cả run chết sau khi lấy khoá (TASK-008) | Đã rà đạt. Mở PR sau khi #58 đã merge |
| `fix/TASK-011-ac-table-note` | `cf4d3a6` | Cảnh báo dòng SPEC ngoài bảng AC (TASK-011) | Đã rà đạt. Sẵn sàng mở PR |
| `docs/TASK-009-tailnet-allow-all` | `368b994` | ADR-010, dừng khẩn cấp, thử key (TASK-009) | Đã rà đạt. Sẵn sàng mở PR |
| `feat/TASK-009-no-omniroute-key` | `dcf88e8` | Bỏ key OmniRoute | **Đã dừng, đừng merge** |

SHA khác với số ghi trong kết quả rà là do nhánh đã được đồng bộ thêm từ `testing` hoặc thêm tài liệu.

Xung đột đã biết khi ghép đều ở cuối phần Handoff của `docs/tasks/TASK-008.md`, `TASK-009.md`, `TASK-011.md`: giữ cả hai phần.

## 3. Việc kế tiếp

1. Cài máy theo mục 1, chạy `check.sh`.
2. Merge #55–#58.
3. Cho một phiên chưa viết W007-8 rà nhánh `fix/TASK-007-w8-janitor`, theo mục 4 của `phien/f31908.md`.
4. Sửa lỗi U+FE0E/FE0F ở `check_patch.sh` theo mục 3 của `phien/f31908.md`, rồi rà lại.
5. Mở PR vào `testing` cho các nhánh đã rà, chờ CI Linux.
6. Báo cáo đợt `testing` → `main` để Owner duyệt.
7. Sau khi vào `main`: nâng SHA ở repo thử, cài `agent.yml`, `janitor.yml`, `AGENTS.md`, rồi chạy `docs/RUNBOOK.md` 3.2–3.8. Đây là bằng chứng thật đầu tiên cho TASK-006 đến 011.

## 4. Câu chờ Owner

1. Có cho Worker tự push và tự merge PR vào `testing` theo TASK-020 không. Lần push ngày 2026-12-23 đã được Owner đồng ý.
2. Merge #55–#58 vào `testing`.
3. Tạo 5 nhãn `ai:plan`, `ai:build`, `ai:running`, `ai:done`, `ai:failed` ở repo thử.
4. TASK-007 AC3: chấp nhận khoảng rất ngắn issue mang cả nhãn kết quả và `ai:running`.
5. Cho một reviewer độc lập rà `publish.sh` và `pr.sh`; cả ba phiên đều đã từng sửa hai file này.
6. Tick TASK-006 AC1–AC3 (reviewer độc lập kết luận đạt trên macOS), sau khi có CI Linux và hai PR thử.
7. TASK-014: kết luận điều khoản thuê bao, bảng ba issue. TASK-012: 3–5 SPEC thật, 10 issue, 14 ngày theo dõi.
8. Xoá nhánh thử `probe/hanh-vi` ở repo thử.

Đã được Owner quyết:

- Bug hunt thủ công cho TASK-007, 008, 010, 011.
- Tailnet cho phép hết, gồm `tag:ci`; OmniRoute vẫn dùng key riêng cho CI; hai địa chỉ là secret. Nhánh bỏ key `dcf88e8` đã dừng, **đừng merge**.
- Worktree mới đặt trong `target/<tên job>`; dọn khi không dùng.

## 5. Mở phiên đầu tiên trên Windows

```sh
cd ~/workspace/agent-platform && claude
```

Rồi gõ:

> Đọc target/ban-giao/docs/ban-giao-windows/BAN-GIAO.md và các file trong phien/. Kiểm lại SHA trên GitHub trước khi làm. Bạn là phiên giám sát: trình plan trước khi code, chưa merge vào main khi tôi chưa duyệt.
