# agent-platform

Nền tảng cho AI Software OS: reusable workflow, script và cấu hình agent dùng chung. Repo sản phẩm chỉ giữ các workflow mỏng gọi sang đây, pin theo SHA. Theo thiết kế MVP, Owner giao việc bằng nhãn `ai:plan` / `ai:build` trên issue; mỗi lúc một task; mọi kết quả đi qua SPEC do Owner duyệt, `ci-gate`, và Owner merge.

- [Trang review kiến trúc](docs/review/index.html) (mở bằng trình duyệt) · [Kế hoạch v2.1](docs/DESIGN_v2.md) · Phạm vi: [`docs/PROJECT.md`](docs/PROJECT.md) · Kiến trúc: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)
- [Kế hoạch giao việc](docs/DELIVERY_PLAN.md) · [Tiêu chí MVP](docs/PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21)
- Tiến độ: [`PROGRESS.md`](PROGRESS.md). Hiện tại: GĐ1 (Nền) và GĐ2 (Khoá và vận hành) đã có mã, **chưa chạy trên GitHub**.

Trước khi gọi model thật, cần đạt [M2.5](docs/DESIGN_v2.md#thứ-tự-triển-khai). Các yêu cầu v2.1 chưa được triển khai đầy đủ.

**Bắt đầu tại [hướng dẫn thiết lập](docs/SETUP_GUIDE.md)** để chạy test local và chuẩn bị repo thử. Ở GĐ2, `ai:done` chỉ xác nhận luồng mô phỏng đã hoàn tất. Workflow chưa gọi model hay mở PR.

Repo theo bộ quy tắc engineering-template: `CLAUDE.md` (hiến chương, lệnh), `AGENTS.md` (vai trò, Git), `QUALITY_GATES.md`, mỗi task một file `docs/tasks/TASK-NNN.md`.

## Cấu trúc

| Đường dẫn | Trách nhiệm |
|---|---|
| `.github/workflows/agent.yml` | Reusable: vòng đời task (gate → agent → verify → publish → finalize) |
| `.github/workflows/janitor.yml` | Reusable: dọn khoá quá hạn và issue kẹt ở `ai:running` |
| `.github/workflows/product-ci.yml` | Reusable: CI cho repo sản phẩm (TS + Python), check bắt buộc `ci / ci-gate` |
| `.github/workflows/ci.yml` | CI của chính repo này; check bắt buộc `ci-gate` |
| `.github/actions/setup/` | Cài toolchain theo `.tool-versions`, deps từ lockfile |
| `scripts/ai/` | `lock.sh`, `gate.sh`, `finalize.sh`, `ledger.sh`, `janitor.sh` (hợp đồng ở đầu mỗi file) |
| `scripts/ci/acceptance.sh` | Test chấp nhận theo `status:` của SPEC |
| `scripts/admin/` | `bootstrap_product.sh` (chép `bootstrap/product` sang repo sản phẩm), `apply_ruleset.sh` |
| `bootstrap/product/`, `bootstrap/platform/` | File cho repo sản phẩm; ruleset của hai repo |
| `tests/` | bats; `tests/ai/fixtures/gh` là `gh` giả cho test |
| `CLAUDE.md`, `AGENTS.md`, `QUALITY_GATES.md`, `TECHNICAL_BASELINE.md` | Quy tắc làm việc cho người và agent |
| `PROGRESS.md`, `docs/tasks/` | Tiến độ: mỗi task một dòng và một file |
| `docs/` | `PROJECT`, `DELIVERY_PLAN`, `ARCHITECTURE`, `DOMAIN`, `SECURITY`, `TEST_STRATEGY`, `DESIGN_v2` |
| `templates/` | Mẫu TASK, SPEC, TEST_PLAN, REVIEW |
| `.claude/commands/` | `/start-task`, `/finish-task`, `/review-task`, `/status` |

Lệnh lint/test: `CLAUDE.md` §2.

## Cài đặt (thủ công, Owner làm)

Các bước này cần quyền trên tài khoản GitHub và Tailscale, nên agent không làm thay.

**GĐ1: Nền**
1. Tạo repo public `agent-platform`, thay `__GH_OWNER__` trong `CODEOWNERS`, rồi push. Bật secret scanning, push protection và CodeQL default setup.
2. Khi `ci-gate` đã chạy xanh ít nhất một lần: `scripts/admin/apply_ruleset.sh <owner>/agent-platform platform`.
3. Chép file sang repo sản phẩm: `scripts/admin/bootstrap_product.sh <owner> <sha-platform-trên-main> <đường-dẫn-repo-sản-phẩm>`. Repo sản phẩm cần có các script `format:check`, `lint`, `typecheck`, `test:coverage` trong `package.json`, và bật pyright strict.
4. Khi `ci / ci-gate` đã chạy: `scripts/admin/apply_ruleset.sh <owner>/<sản-phẩm> product`.
5. Tạo GitHub App với quyền: Contents RW, Pull requests RW, Issues RW, **Actions R**, Metadata R; **không** có Workflows. Cài App vào repo sản phẩm.

**GĐ2: Khoá và vận hành** (trong repo sản phẩm)
1. Environment `ai-publish`: secret `APP_CLIENT_ID`, `APP_PRIVATE_KEY`.
2. Environment `ai-agent`: secret `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET`. OAuth client cần scope `auth_keys` và tag `tag:ci`. ACL của tailnet chỉ cho `tag:ci` tới `omniroute:port`.
3. Biến repo: `AI_ENABLED=true`, `OMNIROUTE_HEALTH_URL=<url kiểm sức khoẻ OmniRoute trong tailnet>`.
4. Tạo nhánh sổ cái, một lần: `git switch --orphan ledger && git commit --allow-empty -m "ledger: init" && git push origin ledger`.

## Kiểm chứng trên GitHub

Chạy trên repo sản phẩm thử. Ghi kết quả vào Handoff của task tương ứng.

**GĐ1** (TASK-002). Mỗi PR thử dưới đây phải cho `ci / ci-gate` đúng như cột kết quả:

| PR thử | `ci / ci-gate` |
|---|---|
| Thay đổi sạch, có test | xanh |
| Lỗi lint TS / lỗi type Python | đỏ |
| Code mới không có test (phủ dòng thay đổi < 85%) | đỏ |
| Workflow có `${{ github.event.issue.title }}` trong `run:` | đỏ (zizmor) |
| `tests/acceptance/<id>/` xanh khi SPEC còn `status: approved` | đỏ |

**GĐ2** (TASK-003):

| Kịch bản | Kết quả mong đợi |
|---|---|
| Gắn `ai:plan` cho issue do Owner viết | `ai:running` → `ai:done`; ref `refs/locks/ai` xuất hiện rồi mất; thêm một dòng ở `ledger/YYYY-MM.jsonl` |
| Gắn hai nhãn `ai:plan` gần nhau | Một issue chạy; issue kia nhận comment "đang bận" và bị gỡ nhãn |
| Cancel run đang chạy | finalize nhả khoá, issue sang `ai:failed` |
| Cancel cả finalize (hoặc xoá run) | janitor dọn ở lần chạy sau khi đủ điều kiện (TTL 50 phút, lịch chạy mỗi 15 phút) |
| `AI_ENABLED=false` | gate bỏ qua, không khoá |
| Tài khoản phụ (quyền read) gắn nhãn | gate bỏ qua, không comment |
| Sửa `OMNIROUTE_HEALTH_URL` thành địa chỉ sai | job agent lỗi sau khi lệnh kiểm tra kết nối thất bại (timeout của curl là 10 giây), khoá được nhả |
| Đổi `platform_ref` khác SHA ở `uses:` | gate lỗi ngay ở bước đối chiếu |

## Lưu ý về ruleset

Repo sản phẩm bắt buộc 1 lượt duyệt của code owner. GitHub không cho tác giả tự duyệt PR của mình, nên Owner (vai admin) được bypass riêng lượt duyệt khi merge PR do mình mở. PR và `ci-gate` nằm ở ruleset khác, không ai bypass được. PR do App mở vẫn cần Owner duyệt. Repo platform chỉ bắt buộc PR và `ci-gate`.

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
