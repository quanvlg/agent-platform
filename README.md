# agent-platform

Nền tảng cho AI Software OS: reusable workflow, script và cấu hình agent dùng chung. Repo sản phẩm chỉ giữ các workflow mỏng gọi sang đây, pin theo SHA. Theo thiết kế MVP, Owner giao việc bằng nhãn `ai:plan` / `ai:build` trên issue; mỗi lúc một task; mọi kết quả đi qua SPEC do Owner duyệt, `ci-gate`, và Owner merge.

- [Lộ trình MVP và Full](docs/ROADMAP.md) · [Hướng dẫn cho worker](docs/tasks/WORKER_GUIDE.md) · [Kế hoạch v2.1](docs/DESIGN_v2.md) · Phạm vi: [`docs/PROJECT.md`](docs/PROJECT.md) · Kiến trúc: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)
- [Kế hoạch giao việc](docs/DELIVERY_PLAN.md) · [Tiêu chí MVP](docs/PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21)
- Tiến độ: [`PROGRESS.md`](PROGRESS.md). Hiện tại: đã có mã cho CI, khoá, vận hành và cả hai luồng `ai:plan`, `ai:build` tới bước mở PR, **chưa chạy trên repo sản phẩm**.

Trước khi gọi model thật, cần đạt [M2.5](docs/DESIGN_v2.md#thứ-tự-triển-khai). Các yêu cầu v2.1 chưa được triển khai đầy đủ.

**Bắt đầu:** chạy `bash scripts/check.sh` để kiểm tra trên máy, xem [công cụ khuyên dùng](docs/RECOMMENDED.md), rồi làm theo mục Cài đặt để chuẩn bị repo thử. Workflow có gọi model thật và mở PR, nên trước khi đặt `AI_ENABLED=true` hãy đi theo [checklist thử trên GitHub](docs/RUNBOOK.md#3-thử-trên-github-thật).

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
| `docs/` | `PROJECT`, `DELIVERY_PLAN`, `ARCHITECTURE`, `DOMAIN`, `SECURITY`, `TEST_STRATEGY`, `DESIGN_v2`, `RUNBOOK`, `RECOMMENDED` |
| `templates/` | Mẫu TASK, SPEC, REVIEW |
| `.claude/commands/` | `/start-task`, `/finish-task`, `/review-task`, `/status` |

Lệnh lint/test: `CLAUDE.md` §2.

## Cài đặt (thủ công, Owner làm)

Các bước này cần quyền trên tài khoản GitHub và Tailscale, nên agent không làm thay.

**GĐ1: Nền**
1. Tạo repo public `agent-platform`, thay `__GH_OWNER__` trong `CODEOWNERS`, rồi push. Bật secret scanning, push protection và CodeQL default setup.
2. Khi `ci-gate` đã chạy xanh ít nhất một lần: `scripts/admin/apply_ruleset.sh <owner>/agent-platform platform`.
3. Chép file sang repo sản phẩm: `scripts/admin/bootstrap_product.sh <owner> <sha-platform-trên-main> <đường-dẫn-repo-sản-phẩm>`. Repo sản phẩm cần có các script `format:check`, `lint`, `typecheck`, `test:coverage` trong `package.json`, và bật pyright strict.
   Script giữ nguyên file đã có, nên đối chiếu từng file bị bỏ qua với `bootstrap/product/`. Trong mỗi workflow, SHA sau `@` ở `uses` phải trùng `platform_ref`.
4. Khi `ci / ci-gate` đã chạy: `scripts/admin/apply_ruleset.sh <owner>/<sản-phẩm> product`.
5. Tạo GitHub App với quyền: Contents RW, Pull requests RW, Issues RW, **Actions R**, Metadata R; **không** có Workflows. Cài App vào repo sản phẩm.

**GĐ2: Khoá và vận hành** (trong repo sản phẩm)

Tạo environment ở Settings → Environments. Với **cả hai** environment, đặt "Deployment branches and tags" là "Selected branches and tags" và chỉ thêm một quy tắc loại Branch tên `main`. Nhờ đó workflow chạy ở nhánh khác không đọc được secret.

1. Environment `ai-publish`: secret `APP_CLIENT_ID` (Client ID của GitHub App ở GĐ1 bước 5), `APP_PRIVATE_KEY` (toàn bộ nội dung file private key `.pem` của App).
2. Environment `ai-agent`: secret `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET`, `OMNIROUTE_CI_KEY` (key OmniRoute riêng cho CI), `OMNIROUTE_HEALTH_URL` (URL kiểm sức khoẻ OmniRoute trong tailnet), `OMNIROUTE_BASE_URL` (URL API OmniRoute cho Claude Code trong tailnet). Hai URL là secret để không hiện trong log công khai; viết tên máy bằng chữ thường, vì GitHub che đúng từng chữ; nên dùng tên đầy đủ của máy trong tailnet thay cho tên ngắn, vì tên ngắn dễ trùng chữ trong output của job và GitHub sẽ bỏ trống output đó; giữ sẵn giá trị ở nơi riêng, vì GitHub không cho xem lại secret. OAuth client cần scope `auth_keys` và tag `tag:ci`. Luật của tailnet cho phép hết, gồm cả `tag:ci`; OmniRoute vẫn đòi key, và CI dùng key riêng để thu hồi được mà không ảnh hưởng máy khác ([ADR-010](docs/ARCHITECTURE.md#architecture-decisions)). Thử key theo [RUNBOOK 3.2](docs/RUNBOOK.md#32-chuẩn-bị) bước 2.

   Không đặt các secret này ở cấp repo (Settings → Secrets and variables → Actions → Secrets).
3. Biến repo (cùng trang, tab Variables): `AI_ENABLED=true`. Không đặt địa chỉ OmniRoute ở đây.
4. Tạo nhánh sổ cái, một lần: `git switch --orphan ledger && git commit --allow-empty -m "ledger: init" && git push origin ledger`.
5. Kiểm cài đặt, chạy từ gốc repo `agent-platform` bằng `gh` đã đăng nhập tài khoản admin: `bash scripts/admin/check_setup.sh <owner>/<sản-phẩm>`. Mọi dòng phải là `PASS`.

Lịch `janitor` chạy vào phút 7, 22, 37, 52 nhưng GitHub có thể chạy trễ. Với repo public, GitHub tắt lịch sau 60 ngày repo không hoạt động. Bật lại: vào tab Actions, chọn `janitor`, bấm Enable workflow; hoặc bấm Run workflow để chạy tay một lần.

## Kiểm chứng trên GitHub

Chạy trên repo sản phẩm thử. Ghi kết quả vào Handoff của task tương ứng.

**GĐ1** (TASK-002). Mỗi PR thử dưới đây phải cho `ci / ci-gate` đúng như cột kết quả:

| PR thử | `ci / ci-gate` |
|---|---|
| Thay đổi sạch, có test | xanh |
| Lỗi lint TypeScript | đỏ |
| Code mới không có test (phủ dòng thay đổi < 85%) | đỏ |
| Workflow có `${{ github.event.issue.title }}` trong `run:` | đỏ (zizmor) |
| `tests/acceptance/<id>/` xanh khi SPEC còn `status: approved` | đỏ |

**GĐ2** (TASK-003):

| Kịch bản | Kết quả mong đợi |
|---|---|
| Gắn `ai:plan` cho issue do Owner viết | `ai:running` → `ai:done`; ref `refs/locks/ai` xuất hiện rồi mất; thêm một dòng ở `ledger/YYYY-MM.jsonl` |
| Gắn hai nhãn `ai:plan` gần nhau | Một issue chạy; issue kia nhận comment "đang bận" và bị gỡ nhãn |
| Cancel run đang chạy | finalize nhả khoá, issue sang `ai:failed` |
| Cancel cả finalize (hoặc xoá run) | janitor dọn ở lần chạy kế tiếp (lịch 15 phút một lần) khi thấy run đã kết thúc hoặc không còn. Run còn chạy quá TTL (115 phút) thì janitor giữ khoá và báo lỗi để Owner huỷ run |
| `AI_ENABLED=false` | gate bỏ qua, không khoá |
| Tài khoản phụ (quyền read) gắn nhãn | gate bỏ qua, không comment |
| Sửa secret `OMNIROUTE_HEALTH_URL` thành địa chỉ sai | job agent lỗi sau khi lệnh kiểm tra kết nối thất bại (timeout của curl là 10 giây), khoá được nhả |
| Đổi `platform_ref` khác SHA ở `uses:` | gate lỗi ngay ở bước đối chiếu |

## Lưu ý về ruleset

Repo sản phẩm bắt buộc 1 lượt duyệt của code owner. GitHub không cho tác giả tự duyệt PR của mình, nên Owner (vai admin) được bypass riêng lượt duyệt khi merge PR do mình mở. PR và `ci-gate` nằm ở ruleset khác, không ai bypass được. PR do App mở vẫn cần Owner duyệt. Ruleset của platform bắt buộc PR và `ci-gate` trên `main`. Trên `testing`, Worker phải tự kiểm tra các điều kiện trước khi merge.

## Vòng làm việc hằng ngày

```
/status → /start-task → code + test → /finish-task → PR vào testing → review + CI → Worker merge
/prepare-main-pr → Owner hoặc Boss Control duyệt và giao agent → PR vào main → review + CI → agent được giao merge
```

- Trên platform, Human tạo hoặc duyệt task (G0) và duyệt kế hoạch High risk. Worker tự merge PR của mình vào `testing` khi đủ điều kiện. Chỉ đưa cả đợt vào `main` sau [báo cáo](templates/MAIN_PR_REPORT.md), phê duyệt và phân công theo [AGENTS §5](AGENTS.md) và [RUNBOOK §1](docs/RUNBOOK.md).
- Repo sản phẩm vẫn yêu cầu Owner duyệt SPEC và merge PR.
- AI làm theo `CLAUDE.md` §6 và ghi Handoff vào task file. Nhờ vậy phiên làm việc sau, hoặc agent khác, đọc là làm tiếp được.
- `bash scripts/check-progress.sh` chạy ở local và trong CI để giữ `PROGRESS.md` khớp với các task file.
