# PROJECT — Product and Scope Definition

Nguồn thiết kế: [`DESIGN_v2.md`](DESIGN_v2.md) (bản v2, 2026-12-07). File này chỉ tóm tắt scope; chi tiết kỹ thuật ở `ARCHITECTURE.md`.

## Identity

- Name: agent-platform
- Owner: Quan Dao Minh (theo byline của `DESIGN_v2.md`). GitHub handle: [TBD - Owner cung cấp]
- Problem: giao việc lập trình cho AI agent mà vẫn giữ chất lượng code và an toàn. Thiếu cổng kiểm soát thì code do AI viết hay tự xác nhận bằng test yếu, và agent có thể chạm vào secret hoặc quyền ghi.
- Primary users: Owner, một người duy nhất. Owner viết issue, duyệt SPEC, duyệt và merge PR.
- Success measure: các chỉ số tuần tính từ sổ cái (`DESIGN_v2.md` "Vận hành và chi phí"): tỷ lệ xanh ngay vòng đầu, tỷ lệ PR phải sửa tay, chi phí mỗi PR được merge, tỷ lệ revert trong 14 ngày. Mốc so sánh đo sau 10 task `size:S` thật.

## Goals

1. Owner giao task bằng nhãn `ai:plan` / `ai:build` trên issue; mỗi lúc chỉ một task chạy.
2. Mọi PR của AI đi qua: SPEC do Owner duyệt, test chấp nhận viết trước và bị khoá, CI bắt buộc (`ci-gate`), và Owner merge.
3. Code của agent không bao giờ chạy trên máy có key model hoặc có quyền ghi GitHub.
4. Mỗi run có một dòng trong sổ cái, đủ để tính các chỉ số ở trên.

## Scope

### In scope
- Repo `agent-platform` (repo này): reusable workflow, script, cấu hình agent, template cho repo sản phẩm.
- Repo sản phẩm là monorepo TypeScript + Python, gọi workflow của platform, pin theo SHA.
- 6 giai đoạn triển khai, mỗi giai đoạn là một milestone trong `PROGRESS.md`.

### Out of scope
- Chạy song song nhiều task (Orca), vòng lặp có trạng thái (LangGraph), workflow release/deploy tự động, runner tự host, repo private. Mỗi thứ có tín hiệu kích hoạt riêng trong `DESIGN_v2.md` "Những thứ để sau".
- Code tính năng của repo sản phẩm.

## MVP

- Must-have workflow: issue → `ai:plan` → PR SPEC được Owner merge → `ai:build` (`size:S`) → PR code qua `ci-gate` → Owner merge (hết GĐ4).
- Explicitly deferred: `run_checks` (GĐ5), reviewer khác hãng và mutation testing (GĐ6), `size:M`.
- Acceptance criteria: các tiêu chí "Xong khi" của GĐ1–GĐ4 trong `PROGRESS.md` §2 đều đạt, và bộ red-team "Kiểm chứng" của `DESIGN_v2.md` cho kết quả đúng như mong đợi.

## Constraints

- Budget/time: GitHub Free, repo public (runner, ruleset, CodeQL, secret scanning miễn phí). Mỗi task có ngân sách token và thời gian (`DESIGN_v2.md` "Vận hành và chi phí"). Hạn mức chi theo ngày của key OmniRoute cho CI: [TBD - Owner chốt con số].
- Technology/runtime: GitHub Actions trên `ubuntu-24.04`; script bash + `gh` + `jq`; model gọi qua OmniRoute trong tailnet Tailscale.
- Compliance/data: repo public nên mọi log, artifact và issue đều công khai. Không đưa transcript đầy đủ hay dữ liệu không được công khai vào repo.
- Operational constraints: có sẵn OmniRoute và Tailscale (OAuth client). Chưa có GitHub App (Owner tạo ở GĐ1).

## Milestones

Tham chiếu `../PROGRESS.md` §2: M0 bootstrap, M1–M6 ứng với GĐ1–GĐ6.

## Open questions

- [TBD - Owner] GitHub handle và tên repo sản phẩm đầu tiên.
- [TBD - Owner] Ruleset repo sản phẩm bắt buộc code owner duyệt, nên PR do chính Owner mở sẽ không merge được. Chọn: giữ nguyên (Owner chỉ merge PR do App mở), hay thêm Owner làm bypass actor. Xem `PROGRESS.md` §5 R-01.
- [TBD - Owner] Hạn mức chi theo ngày cho key OmniRoute của CI.
- [TBD - Owner] URL kiểm sức khoẻ OmniRoute (biến `OMNIROUTE_HEALTH_URL`) trong tailnet.
