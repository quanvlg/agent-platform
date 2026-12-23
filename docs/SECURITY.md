# SECURITY — Threats and Controls

## 0. Thao tác cần Human Owner phê duyệt

Human Owner có quyền cao nhất (`CLAUDE.md` §1). Agent **không được tự ý** làm các thao tác trong danh sách dưới đây. Khi Owner yêu cầu rõ ràng một thao tác trong danh sách, trước khi thực hiện agent phải:

1. Nêu ngắn gọn rủi ro và cách rollback.
2. Xác nhận đúng target: môi trường, tài nguyên, phạm vi.
3. Ghi lại phê duyệt (ai, khi nào, phạm vi) vào task file hoặc PR.

Phê duyệt chỉ có hiệu lực cho đúng thao tác đó. Không được tự hiểu là áp dụng luôn cho lần sau.

- Xóa hoặc sửa hàng loạt dữ liệu: `DROP`, `TRUNCATE`, `DELETE`/`UPDATE` không có điều kiện hẹp; xóa volume, bucket hoặc file dữ liệu.
- Chạy migration trên bất kỳ môi trường nào ngoài local.
- Deploy, restart hay đổi cấu hình production.
- Tạo, đổi hoặc thu hồi secret, khóa, quyền truy cập.
- `git push --force`, rewrite history đã push, xóa branch hoặc tag dùng chung.
- Đưa secret, credential hoặc dữ liệu cá nhân vào code, commit, log, prompt, Issue, PR hay tài liệu. Agent không bao giờ **tự** làm việc này. Nếu Owner yêu cầu, agent cảnh báo rõ nguy cơ bị lộ (lịch sử git, CI log) và đề xuất phương án an toàn hơn trước khi làm. Khi phát hiện secret đã lộ: khuyến nghị Owner thu hồi và tạo secret mới ngay, không chỉ xóa khỏi code.

Kể cả khi đã được duyệt, vẫn phải làm theo quy trình ở mục "Production safety" bên dưới.

## Scope and classification

- Data types: mã nguồn, issue, log CI, sổ cái chi phí. Tất cả đều công khai vì repo public. Không xử lý dữ liệu cá nhân.
- Sensitive assets: private key của GitHub App (`APP_PRIVATE_KEY`, có quyền ghi); OAuth client của Tailscale (`TS_OAUTH_*`, vào được mọi máy trong tailnet); key OmniRoute cho CI (`OMNIROUTE_CI_KEY` từ GĐ3, dùng lượt của gói thuê bao); địa chỉ OmniRoute trong tailnet (`OMNIROUTE_HEALTH_URL`, `OMNIROUTE_BASE_URL`, không phải key nhưng không để lộ ra log công khai).
- Applicable legal/contractual requirements: Assumption: không có. Chờ Owner xác nhận ở W014-1, trước đợt thử tay. Điều khoản dùng model của từng hãng qua OmniRoute: [TBD - Owner].

## Threat register

| Threat | Asset/impact | Likelihood | Control | Owner |
|---|---|---|---|---|
| Credential leakage | App key, Tailscale OAuth, key model | Trung bình (repo public, log công khai) | Secret chỉ nằm trong environment; `verify` không có environment; `persist-credentials: false`; token App thu quyền theo job (`permission-*`); key model là key riêng, thu hồi được ngay | Owner |
| Lộ OAuth client Tailscale, hoặc máy trong tailnet (gồm runner của job `agent`) bị chiếm | Mọi máy trong tailnet | Thấp | Owner chấp nhận (ADR-010): luật allow-all nên không chặn được máy này tới máy khác. Còn lại: `TS_OAUTH_*` chỉ nằm trong environment `ai-agent`, chỉ cho nhánh `main`; model không có shell; `verify` không vào tailnet; gọi model vẫn cần key OmniRoute | Owner |
| Unauthorized access | Kích hoạt AI, tốn chi phí | Cao (ai cũng mở issue được) | Kiểm quyền write của người gắn nhãn qua API; chỉ nhận issue do OWNER viết; `AI_ENABLED` | Owner |
| Data exposure | Transcript, prompt | Trung bình | Không upload transcript đầy đủ; artifact giữ 3 ngày | Owner |
| Malicious input (prompt injection, template injection) | Workflow, quyền ghi | Cao | Không nội suy `github.event.*` vào `run:` (zizmor kiểm); hash body issue lúc gắn nhãn; agent không đọc comment; allowlist đường dẫn ở `publish` (GĐ3+) | Owner |
| Supply chain (action, deps) | Mọi job | Trung bình | Action pin theo SHA; Dependabot với cooldown 7 ngày; `pnpm install --ignore-scripts`; lockfile frozen | Owner |
| Platform bị đổi phiên bản | Script chạy với quyền ghi | Thấp | Caller pin SHA; gate đối chiếu `platform_ref` với `job_workflow_sha` (OIDC) | Owner |
| Kẹt hàng đợi / chạy chồng | Chi phí, trạng thái sai | Trung bình | Khoá ref nguyên tử; `finalize` với `if: always()`; `janitor` 15 phút/lần | Owner |
| Destructive operation | Nhánh `main` | Thấp | Ruleset: bắt buộc PR + `ci-gate`, cấm force-push/xoá, không ai bypass; trên repo sản phẩm, lượt duyệt của code owner chỉ admin bypass được và chỉ qua PR; App không có quyền Workflows | Owner |

## Secrets

- Không hardcode hoặc commit secrets.
- Không đưa secrets vào log, prompt, Issue, PR hoặc tài liệu.
- Cấp quyền tối thiểu; tách credential theo môi trường khi cần.
- Rotation/revocation: khi có sự cố, làm theo [Dừng khẩn cấp](#dừng-khẩn-cấp). Xoay key định kỳ: [TBD - Owner chốt chu kỳ].

| Secret | Nơi lưu | Job dùng |
|---|---|---|
| `APP_CLIENT_ID`, `APP_PRIVATE_KEY` | environment `ai-publish` (repo sản phẩm) | gate, publish, finalize, janitor |
| `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET` | environment `ai-agent` | agent |
| `OMNIROUTE_CI_KEY` (từ GĐ3) | environment `ai-agent` | agent |
| `OMNIROUTE_HEALTH_URL`, `OMNIROUTE_BASE_URL` | environment `ai-agent` | agent |

### Dừng khẩn cấp

Owner làm đủ các bước, theo thứ tự:

1. Đặt biến repo `AI_ENABLED=false`. Bước này chỉ chặn việc mới.
2. Huỷ mọi run `agent` đang chạy trong tab Actions.
3. Thu hồi private key của GitHub App.
4. Xoá key OmniRoute của CI trong OmniRoute.
5. Xoá OAuth client của CI trong Tailscale.
6. Ở trang Keys của Tailscale, thu hồi mọi auth key lạ. Ai có OAuth client thì có thể đã tạo auth key riêng, và key đó sống tới 90 ngày.
7. Ở trang Machines của Tailscale, gỡ mọi node `tag:ci` và mọi máy lạ, kể cả máy không mang `tag:ci`. Luôn gỡ node; không dựa vào việc xoá OAuth client để ngắt chúng.

## Access control

- Authentication method: GitHub App installation token (ngắn hạn, thu hồi khi job kết thúc); OIDC của Actions để đối chiếu SHA platform; Tailscale OAuth tạo node ephemeral.
- Roles/permissions: GitHub App có Contents RW, Pull requests RW, Issues RW, **Actions R** (janitor đọc trạng thái run), Metadata R; **không** có Workflows. Mỗi job xin token với quyền hẹp hơn quyền của App.
- Service/agent permissions: luật của tailnet cho phép hết, gồm cả `tag:ci` (ADR-010); gọi model vẫn cần key OmniRoute riêng của CI. Claude không có shell và không đọc cấu hình trong workspace (GĐ3+, `DESIGN_v2.md` "Chạy Claude an toàn").
- Human Owner duyệt production, thao tác phá hủy, thay đổi quyền, migration nhạy cảm, mọi SPEC và merge mọi PR của repo sản phẩm.
- Riêng PR của `agent-platform` áp dụng [AGENTS §5](../AGENTS.md). Worker được merge PR của mình vào `testing` khi đủ điều kiện. Để vào `main`, lưu bằng chứng Owner hoặc Boss Control được ủy quyền duyệt và giao agent cho đúng đợt trước khi mở PR. Không dùng phê duyệt này thay cho §0 hoặc các gate High risk.

## Data protection

- Data minimization: sổ cái chỉ ghi số liệu run, không ghi nội dung prompt.
- Retention/deletion: artifact 3 ngày; sổ cái giữ vô thời hạn.
- Encryption requirements: không có yêu cầu riêng ngoài mặc định của GitHub và Tailscale.
- Backup/recovery: không cần; mất sổ cái chỉ mất số liệu.
- Production data in development: không áp dụng.

## Logging and audit

- Mask secrets and sensitive fields.
- Do not log full payloads by default.
- Audit sensitive actions where required: mỗi run có comment trên issue khi thất bại, và một dòng sổ cái.
- Log retention/access: theo mặc định của GitHub Actions; repo public nên ai cũng đọc được.

## Production safety

Before destructive or production action:
1. Confirm exact target and impact.
2. Confirm authorization and approval.
3. Confirm backup/recovery where applicable.
4. Define verification and rollback.
5. Record outcome.

## Compliance

| Requirement | Applies? | Evidence / owner |
|---|---|---|
| Personal data | Không (Assumption) | Repo public, không xử lý dữ liệu cá nhân; chờ Owner xác nhận |
| Sector-specific regulation | Không | — |
| Contractual obligations | [TBD] | Điều khoản dùng model qua OmniRoute; Owner xác nhận |
