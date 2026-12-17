# PROJECT — Product and Scope Definition

Nguồn thiết kế: [`DESIGN_v2.md`](DESIGN_v2.md) (bản v2.1, 2026-12-16). File này chỉ tóm tắt scope; chi tiết kỹ thuật ở `ARCHITECTURE.md`.

## Identity

- Name: agent-platform
- Owner: Quan Dao Minh ([@quanvlg](https://github.com/quanvlg), Owner xác nhận ngày 2026-12-16).
- Problem: giao việc lập trình cho AI agent mà vẫn giữ chất lượng code và an toàn. Thiếu cổng kiểm soát thì code do AI viết hay tự xác nhận bằng test yếu, và agent có thể chạm vào secret hoặc quyền ghi.
- Primary users: Owner, một người duy nhất. Owner viết issue, duyệt SPEC, duyệt và merge PR.
- Success measure: các chỉ số tuần tính từ sổ cái (`DESIGN_v2.md` "Vận hành và chi phí"): tỷ lệ xanh ngay vòng đầu, tỷ lệ PR phải sửa tay, chi phí mỗi PR được merge, tỷ lệ revert trong 14 ngày. Mốc so sánh đo sau 10 task `size:S` thật.

## Hiện trạng

GĐ1 có CI và mẫu ruleset. GĐ2 có cơ chế khoá, dọn khoá và ghi sổ cái. [Các job mô phỏng](../.github/workflows/agent.yml#L134-L170) chưa sinh SPEC hay PR. Xem [tiến độ](../PROGRESS.md) để phân biệt kết quả kiểm tra local và các kịch bản chờ chạy trên GitHub.

## Goals

1. Owner giao task bằng nhãn `ai:plan` / `ai:build` trên issue; mỗi lúc chỉ một task chạy.
2. Mọi PR của AI đi qua: SPEC do Owner duyệt, test chấp nhận viết trước và bị khoá, CI bắt buộc (`ci-gate`), và Owner merge.
3. Code của agent không bao giờ chạy trên máy có key model hoặc có quyền ghi GitHub.
4. Mỗi run có một dòng trong sổ cái, đủ để tính các chỉ số ở trên.

## Scope

### In scope
- Repo `agent-platform` (repo này): reusable workflow, script, cấu hình agent, template cho repo sản phẩm.
- Repo sản phẩm là monorepo TypeScript + Python, gọi workflow của platform, pin theo SHA.
- 6 giai đoạn và mốc M2.5 để kiểm chứng trước lần gọi model đầu tiên.

### Out of scope
- Chạy song song nhiều task (Orca), vòng lặp có trạng thái (LangGraph), workflow release/deploy tự động, runner tự host, repo private. Mỗi thứ có tín hiệu kích hoạt riêng trong `DESIGN_v2.md` "Những thứ để sau".
- Code tính năng của repo sản phẩm.

## MVP

- Must-have workflow: issue → `ai:plan` → PR SPEC được Owner merge → `ai:build` (`size:S`) → PR code qua `ci-gate` → Owner merge (hết GĐ4).
- Explicitly deferred: `run_checks` (GĐ5), reviewer khác hãng và mutation testing (GĐ6), `size:M`.
- Acceptance criteria: đạt M1–M4 gồm M2.5 theo [kế hoạch v2.1](DESIGN_v2.md#thứ-tự-triển-khai), qua các kịch bản kiểm chứng thuộc MVP và có đánh giá 10 issue theo ngưỡng Owner duyệt. Kịch bản mutation thuộc M6.

### Tiêu chí nghiệm thu MVP v2.1

Mã AC dưới đây áp dụng xuyên suốt [kịch bản](DOMAIN.md#domain-acceptance-scenarios), [kiểm thử](TEST_STRATEGY.md#3-test-design) và [phân công](DELIVERY_PLAN.md). AC1, AC2… trong từng task là tiêu chí chi tiết nội bộ. Đây là mục tiêu, chưa phải kết quả nghiệm thu.

| Yêu cầu | AC | Kết quả Owner quan sát được |
|---|---|---|
| FR-01 · CI bắt buộc | AC-01 | 5 PR thử cho đúng kết quả, ruleset chặn PR thiếu duyệt hoặc CI đỏ, platform xanh trên main. |
| FR-02 · Điều phối | AC-02 | 8 ca vận hành và 3 giả định GitHub được xác minh. Chỉ một run hợp lệ giữ khoá. |
| FR-03 · Test theo SPEC | AC-03 | Mỗi AC có test chạy thật, đỏ đúng lý do trước build và xanh sau build. Lỗi hạ tầng hoặc thiếu test chặn PR. |
| FR-04 · Phục hồi | AC-04 | Sau sự cố không cấp khoá chồng, không tạo PR trùng và khôi phục được trạng thái issue. |
| FR-05 · Ngân sách | AC-05 | Không gọi model khi thiếu hạn mức hoặc có thể vượt trần. Đối soát đủ chi phí kể cả retry. |
| FR-06 · Lập SPEC | AC-06 | Owner duyệt 3–5 SPEC thật. Nội dung khớp issue đã chốt và từng AC có bằng chứng. |
| FR-07 · Build S | AC-07 | Tối đa 2 vòng, verify cách ly, chỉ publish patch đã kiểm. Owner duyệt PR sau khi khoá được nhả. |
| FR-08 · Đánh giá MVP | AC-08 | Đối soát 10 issue S liên tiếp theo ngưỡng đã được Owner duyệt, ghi quyết định tiếp tục, sửa hoặc dừng. |

## Constraints

- Budget/time: GitHub Free, repo public (runner, ruleset, CodeQL, secret scanning miễn phí). Mỗi task có ngân sách token và thời gian (`DESIGN_v2.md` "Vận hành và chi phí"). Hạn mức chi theo ngày của key OmniRoute cho CI: [TBD - Owner chốt con số].
- Technology/runtime: GitHub Actions trên `ubuntu-24.04`; script bash + `gh` + `jq`; model gọi qua OmniRoute trong tailnet Tailscale.
- Compliance/data: repo public nên mọi log, artifact và issue đều công khai. Không đưa transcript đầy đủ hay dữ liệu không được công khai vào repo.
- Operational constraints: có sẵn OmniRoute và Tailscale (OAuth client). Chưa có GitHub App (Owner tạo ở GĐ1).

## Milestones

Tham chiếu `../PROGRESS.md` §2: M0 bootstrap, M1–M6 gồm bước kiểm chứng M2.5. M5 có thể bỏ qua theo quyết định có bằng chứng.

## Open questions

- [TBD - Owner] Tên repo sản phẩm đầu tiên để chạy thử GĐ1–GĐ2.
- [TBD - Owner] Ruleset repo sản phẩm bắt buộc code owner duyệt, nên PR do chính Owner mở sẽ không merge được. Chọn: giữ nguyên (Owner chỉ merge PR do App mở), hay thêm Owner làm bypass actor. Xem `PROGRESS.md` §5 R-01.
- [TBD - Owner] Hạn mức chi theo ngày cho key OmniRoute của CI.
- [TBD - Owner] URL kiểm sức khoẻ OmniRoute (biến `OMNIROUTE_HEALTH_URL`) trong tailnet.
