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

- Data types: [TBD]
- Sensitive assets: [TBD]
- Applicable legal/contractual requirements: [TBD]

## Threat register

| Threat | Asset/impact | Likelihood | Control | Owner |
|---|---|---|---|---|
| Credential leakage | [TBD] | [TBD] | Secret manager/env injection, rotation | [TBD] |
| Unauthorized access | [TBD] | [TBD] | Authentication + least privilege | [TBD] |
| Data exposure | [TBD] | [TBD] | Minimize, access control, encryption as required | [TBD] |
| Malicious input | [TBD] | [TBD] | Validate at trust boundaries | [TBD] |
| Destructive operation | [TBD] | [TBD] | Approval, backup, recovery | [TBD] |

## Secrets

- Không hardcode hoặc commit secrets.
- Không đưa secrets vào log, prompt, Issue, PR hoặc tài liệu.
- Cấp quyền tối thiểu; tách credential theo môi trường khi cần.
- Xác định rotation/revocation process: [TBD].

## Access control

- Authentication method: [TBD]
- Roles/permissions: [TBD]
- Service/agent permissions: [TBD]
- Human approval required for: production, destructive actions, access changes, sensitive migrations.

## Data protection

- Data minimization: [TBD]
- Retention/deletion: [TBD]
- Encryption requirements: [TBD]
- Backup/recovery: [TBD]
- Production data in development: [TBD]

## Logging and audit

- Mask secrets and sensitive fields.
- Do not log full payloads by default.
- Audit sensitive actions where required.
- Log retention/access: [TBD].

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
| Personal data | [TBD] | [TBD] |
| Sector-specific regulation | [TBD] | [TBD] |
| Contractual obligations | [TBD] | [TBD] |
