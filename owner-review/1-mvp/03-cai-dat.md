# MVP · Cài đặt cho một repo mới

> Trạng thái mục tiêu. Bước 1–4 đã có script và mẫu, nhưng mẫu còn dùng pnpm (TASK-002 đổi sang npm). Bước 5–8 chưa kiểm trên GitHub thật (TASK-003). Lệnh chính thức nằm ở [README](../../README.md#cài-đặt-thủ-công-owner-làm).

## Cần có trước

- Repo sản phẩm **public** trên GitHub, dùng npm (TypeScript) hoặc uv (Python), có lockfile.
- Lệnh `format:check`, `lint`, `typecheck`, `test:coverage` chạy được trên máy.
- Máy chạy OmniRoute đã vào tailnet, và bật mỗi khi có task.
- `gh` đã đăng nhập bằng tài khoản admin của repo.

## Các bước

| # | Làm gì | Độ khó | Kiểm thế nào |
|---|---|---|---|
| 1 | Lấy SHA mới nhất trên `main` của platform | Dễ | Đủ 40 ký tự |
| 2 | Chạy `bootstrap_product.sh`, so tay các file bị bỏ qua | Dễ | SHA sau `uses:` trùng `platform_ref` ở mọi workflow |
| 3 | Mở PR đưa mẫu vào repo | Vừa | Check `ci / ci-gate` xanh |
| 4 | Chạy `apply_ruleset.sh <repo> product` | Dễ | PR có CI đỏ không merge được |
| 5 | Tạo GitHub App và cài **chỉ** vào repo này | Khó | Có Contents, Pull requests, Issues (ghi) và Actions (đọc); không có Workflows |
| 6 | Tạo hai environment, chỉ cho nhánh `main` dùng | Khó | `ai-publish` giữ khoá App; `ai-agent` giữ khoá Tailscale và địa chỉ OmniRoute |
| 7 | Tailscale: tạo `tag:ci`, OAuth client, luật cho phép hết trong tailnet; OmniRoute tắt yêu cầu API key và không mở cổng ra internet | Vừa | Bước kiểm kết nối trong run đạt |
| 8 | Tạo nhánh `ledger`, đặt `AI_ENABLED=true` | Dễ | Gắn nhãn thử thì có một dòng mới trong sổ cái |

Áp ruleset ở bước 4 sau khi check đã xanh ít nhất một lần. Làm trước thì mọi PR bị kẹt.

## Secret đặt ở đâu

| Tên | Environment | Vùng dùng |
|---|---|---|
| `APP_CLIENT_ID`, `APP_PRIVATE_KEY` | `ai-publish` | gate, publish, finalize, janitor |
| `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET` | `ai-agent` | agent |
| `OMNIROUTE_HEALTH_URL`, `OMNIROUTE_BASE_URL` (địa chỉ, để GitHub che trong log) | `ai-agent` | agent |

- Workflow của repo phải truyền từng secret theo tên cho workflow dùng chung. Mẫu hiện tại **chưa làm** ([V-01](../danh-gia.md#điểm-yếu-và-rủi-ro)).
- Không đặt các secret này ở cấp repo, vì khi đó mọi workflow trong repo đều đọc được.
- Không ghi giá trị secret hay địa chỉ OmniRoute vào file, issue hoặc log.

## Lỗi hay gặp

| Hiện tượng | Nguyên nhân thường gặp |
|---|---|
| Gate báo `platform_ref` không khớp | Chỉ sửa SHA ở một chỗ |
| Bước tạo token App báo thiếu khoá | Secret chưa được truyền, hoặc đặt sai environment |
| Mọi PR chờ check mãi | Tên check trong ruleset khác tên thật |
| Không kết nối được OmniRoute | Máy đang tắt, sai tag, hoặc OmniRoute còn đòi API key |

## Coi là cài xong khi

Tám kịch bản trong [README "Kiểm chứng trên GitHub"](../../README.md#kiểm-chứng-trên-github) đều đạt, có link run kèm theo.

## Gỡ khỏi một repo

Đặt `AI_ENABLED=false`, gỡ App khỏi repo, thu hồi khoá App, xoá OAuth client Tailscale và gỡ node `tag:ci` đang kết nối, rồi mở PR xoá `agent.yml` và `janitor.yml`. CI và ruleset có thể giữ lại.
