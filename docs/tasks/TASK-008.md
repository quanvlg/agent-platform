# TASK-008 — Đo token và đối soát

| Field | Value |
|---|---|
| ID | TASK-008 |
| Status | In Progress |
| Priority | P0 |
| Dependencies | TASK-007 |
| Wave / Parallel | 5 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M2.5 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Biết mỗi lần gọi model tốn bao nhiêu token, và mỗi run đã lấy khoá có đúng một dòng trong sổ cái. Làm bằng dữ liệu giả, trước khi gọi model thật.

## Context / evidence
- `finalize.sh:42-47` đã ghi một dòng cho mỗi run nhưng `tokens`, `model`, `role` luôn là `null`.
- `ledger.sh` chưa kiểm trùng: chạy lại job finalize sẽ ghi dòng thứ hai.

## Scope
### In scope
- [ ] Chuyển kết quả Claude thành dòng token, chống ghi trùng, tìm dòng thiếu, nối vào finalize.
### Out of scope
- [ ] Gọi model thật; tính chỉ số tuần (TASK-012); chi phí tiền.

## Acceptance criteria
- [ ] AC1 (AC-05): Tổng token trong sổ cái khớp từng lần gọi, kể cả gọi lại; thiếu số liệu thì ghi `null`, không ghi 0.
- [ ] AC2 (AC-05): Cùng `run_id` và `attempt` chỉ có một dòng; dòng thiếu được phát hiện và bổ sung đúng một lần.
- [ ] AC3 (AC-05): Khi hết lượt, run dừng với lý do `quota`, không gọi lại.
- [ ] AC4: Review độc lập và bug hunt xong.

## Constraints
- Security/data: sổ cái công khai; không ghi prompt, nội dung trả lời hay URL nội bộ.
- Compatibility: đọc được dòng cũ chưa có `attempt`, coi là 1.
- Do not change: tên các trường đã có.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W008-1 | `usage.sh`: đọc token từ kết quả Claude | Dễ | TASK-007 | Xong · #28 (main) |
| W008-2 | Sổ cái không ghi trùng | Vừa | TASK-007 | Xong · #29 (main). Ghi sổ cái thật thử ở W008-4 |
| W008-3 | `reconcile.sh`: tìm run thiếu dòng | Vừa | TASK-007 | Đang làm · #31 (main). Còn: đối chiếu tên job thật và lần ghi bằng `--input` trên GitHub |
| W008-4 | Nối vào finalize và chạy thử | Khó | W008-1 đến W008-3 | Đang làm · bước 1 đến 4: #38 (main). Còn: bước 5 (chạy thật trên repo thử), bước 6 (review, bug hunt) |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

Ba gói đầu làm song song được, trừ `tests/ai/fixtures/gh`: chỉ W008-3 được sửa file này. Task High: Owner duyệt kế hoạch trước.

### W008-1 · `usage.sh`: đọc token từ kết quả Claude

- **Nhánh:** `feat/TASK-008-w1-usage`
- **Được sửa:** file mới `scripts/ai/usage.sh`, `tests/ai/usage.bats`, `tests/ai/fixtures/claude/*.json`

1. Theo [CONTRACTS §5](../CONTRACTS.md#5-token-và-sổ-cái). Gọi `usage.sh <role> <round> <claude.json>`, in mỗi model một dòng JSON gọn.
2. Mẫu JSON tự viết theo các trường trong CONTRACTS; không chép `session_id`, `uuid` hay nội dung `result` thật.
3. `result` là `ok` khi `is_error` là `false`, còn lại là `error`.
4. Test: một model; hai model; thiếu `outputTokens` thì `null`; `is_error: true`; file không phải JSON thì thoát 1; vai trò lạ thì thoát 2.

**Kiểm:** `tests/ai/usage.bats`.

### W008-2 · Sổ cái không ghi trùng

- **Nhánh:** `fix/TASK-008-w2-ledger`
- **Được sửa:** `scripts/ai/ledger.sh`, `tests/ai/ledger.bats`

1. Sau khi đọc nội dung cũ, nếu đã có dòng cùng `run_id` và `attempt` thì in "đã có, bỏ qua" và thoát 0. Dòng cũ thiếu `attempt` coi là 1.
2. Kiểm lại ở **mỗi** lần thử, vì run khác có thể vừa ghi.
3. Dòng mới không có `run_id` thì thoát 2.
4. Test: trùng; cùng run khác attempt thì ghi thêm; dòng cũ thiếu `attempt`; xung đột 409 rồi phát hiện đã có.
5. Test cũ dùng dòng không có `run_id` thì được bổ sung trường này, trong commit riêng.

**Kiểm:** `tests/ai/ledger.bats`.

### W008-3 · `reconcile.sh`: tìm run thiếu dòng

- **Nhánh:** `feat/TASK-008-w3-reconcile`
- **Được sửa:** file mới `scripts/ai/reconcile.sh`, `tests/ai/reconcile.bats`; `tests/ai/fixtures/gh`

1. `reconcile.sh <YYYY-MM>`: lấy run của workflow `agent.yml` trong tháng (`repos/$REPO/actions/workflows/agent.yml/runs?created=...`, có phân trang).
2. Với mỗi run, lấy job qua `repos/$REPO/actions/runs/<id>/attempts/<n>/jobs`. Run được tính là đã lấy khoá khi có job tên kết thúc bằng `finalize` hoặc `agent` với kết luận khác `skipped`.
3. So với sổ cái theo `run_id` và `attempt`. In mỗi dòng thiếu thành JSON sẵn để đưa vào `ledger.sh`, với `result` lấy từ run, `tokens: null`, `reason: "reconciled"`. Có dòng thiếu thì thoát 3.
4. Script chỉ đọc. Người vận hành xem rồi tự gọi `ledger.sh`.
5. Test: đủ; thiếu một; run bị gate bỏ qua thì không tính; nhiều trang; chạy lại sau khi bổ sung thì hết thiếu.

**Kiểm:** `tests/ai/reconcile.bats`; đối chiếu tên job thật từ link run ở W003-4.

### W008-4 · Nối vào finalize và chạy thử

- **Nhánh:** `feat/TASK-008-w4-wire`. **Dùng repo thử ở bước cuối.**
- **Được sửa:** `scripts/ai/finalize.sh`, `tests/ai/finalize.bats`, `.github/workflows/agent.yml`

1. `finalize.sh` nhận `RUN_ATTEMPT` và `USAGE_FILE`. File thiếu thì `usage: []`, `tokens: null`; không làm hỏng run.
2. Tính `tokens` theo CONTRACTS §5. Test: hai lần gọi cộng đúng; một `null` thì tổng `null`.
3. `agent.yml`: job agent giả ghi `usage.jsonl` mẫu vào artifact; `finalize` tải artifact với `continue-on-error: true`, truyền `RUN_ATTEMPT: ${{ github.run_attempt }}`.
4. Lý do: nếu job `agent` có output `reason` thì `finalize` dùng mã đó thay cho chuỗi "agent: failure". Thử với bản giả trả `quota`.
5. Chạy thật trên repo thử; chạy lại riêng job finalize và xác nhận không có dòng trùng.
6. Review độc lập và bug hunt.

**Kiểm:** link run, dòng sổ cái, kết quả `reconcile.sh`.

## Verification
- Tests: `tests/ai/{usage,ledger,reconcile,finalize}.bats`.
- Commands: `CLAUDE.md` §2.
- Manual: W008-4 bước 5.

## Risk / rollback
- Risk: artifact do job khác tạo có thể sai định dạng.
- Mitigation: đọc bằng `jq`, lỗi thì ghi `null` và cảnh báo.
- Rollback: repo sản phẩm trả SHA platform về bản trước; sổ cái cũ vẫn đọc được.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).

- W008-1 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review và chạy lại test): `usage.sh`, 7 test. Đối chiếu với hai JSON thật của W014-3: khớp. Không có `modelUsage` thì vẫn in một dòng `model: null`, nên W008-4 phải nhận được `null`. Vai trò chỉ gồm `boss` và `worker`.

- W008-2 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review và chạy lại test): chống trùng theo `run_id` và `attempt`, kiểm lại ở mỗi lần thử. Thêm: không đọc được nội dung cũ (vd file trên 1 MB, API trả `encoding: none`) thì dừng, không ghi đè. Cho tới W008-4, `finalize.sh` chưa ghi `attempt`, nên chạy lại finalize bị coi là trùng.

- W008-3 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review và chạy lại test, `tests/ai` 105/105): `reconcile.sh` chỉ đọc, dừng khi danh sách run bị cắt hoặc sổ cái không đọc được. `ledger.sh` chọn file theo `.ts` và gửi nội dung qua `--input`, vì Linux giới hạn mỗi tham số 128 KB. Chưa kiểm trên GitHub thật: tên job và lần ghi bằng `--input` (W008-4). Sổ một tháng quá 1 MB thì cả hai script từ chối.

- Báo cáo W008-4, bước 1 đến 4 (2026-12-22, phiên Claude Code):
  - Đã đổi: `scripts/ai/finalize.sh`, `.github/workflows/agent.yml`, `tests/ai/{finalize,workflow}.bats`; `tests/ai/lock.bats` chỉ thêm env `RUN_ATTEMPT` cho một lời gọi `finalize.sh`.
  - Test đỏ trước khi sửa: 9 test finalize (usage, attempt, `AGENT_REASON`) và 4 test workflow.
  - `usage.jsonl` là dữ liệu không tin cậy: tối đa 50 dòng, 64 KB, chỉ giữ các trường của CONTRACTS §5. Một dòng sai thì bỏ cả file, ghi `usage: []`, `tokens: null` và cảnh báo, không in nội dung.
  - Artifact được tải theo ID và chỉ khi gate chạy ở attempt này. Tải theo tên thì "Re-run failed jobs" sẽ lấy lại artifact cũ và tính token hai lần.
  - Agent lỗi giữa chừng vẫn upload usage. Mã lý do của agent chỉ dùng khi chính job `agent` là `failure`.
  - Giới hạn: `finalize` chết ở attempt 1 rồi chạy lại lẻ thì dòng attempt 2 có `rounds` 0 và `tokens` 0 (từ W010-3; trước đó là `tokens: null`), `result` vẫn có thể là `success`. Dòng của attempt 1 bị thiếu, chỉ lộ ra khi chạy `reconcile.sh`; số token của nó chỉ còn trong artifact (giữ 3 ngày).
  - Chưa chạy: bước 5 và 6; hành vi thật của artifact, output khi job lỗi và `continue-on-error` trên GitHub.

- Bug hunt (2026-12-23, hai phiên Claude Code, Opus): làm thủ công, ba lượt trong cùng một phiên (tìm, tự bác bỏ, kết luận), không dùng skill `bug-hunter`. Owner chấp nhận bug hunt thủ công ngày 2026-12-23.
  - Phạm vi: `usage.sh`, `ledger.sh`, `ledger_lib.sh`, `reconcile.sh` tại `69e8d69`. 1 xác nhận, mức Thấp; 4 bị bác bỏ.
  - `finalize.sh` do phiên giám sát săn thủ công tại `c17cc5b`: phần usage và sổ cái chỉ đọc code, không thấy lỗi mới.
  - Giới hạn, không sửa: run có gate đã lấy khoá rồi chết, mọi job sau bị bỏ qua, thì `reconcile.sh` không báo thiếu dòng. Chưa gọi model nên không mất token. Ở W003-4 kiểm GitHub có giữ output của job gate bị lỗi không; nếu không thì ca này sẽ thường gặp.
  - Bị bác bỏ: `ledger.sh` ghi trùng khi PUT đã ghi mà trả 502; mất dòng khi run khác ghi chen giữa; `modelUsage` sai dạng (tokens ra `null`, không ra 0); một vòng có `usage.jsonl` rỗng (tokens ra `null`).
  - Chưa kiểm: Bash 5, Linux, sổ cái và tên job thật trên GitHub (W008-4 bước 5).

- Sửa `reconcile.sh` cho run mà gate dừng sau khi lấy khoá (2026-12-23, nhánh `fix/TASK-008-gate-reconcile`, phiên Claude Code, Opus):
  - Đã đổi: gate không đạt mà bước "Lấy khoá" đã chạy thì cũng báo. Bước này trong `agent.yml` nay có `name`, và Bats giữ tên khớp hai bên
  - Review độc lập tại `ae74d71` (phiên khác, tác giả `reconcile.sh`): đạt, 75/75 ca của `reconcile.bats` và `workflow.bats` trên bản sao
  - Giới hạn: có thể báo nhầm khi `gate.sh` lỗi trước khi có khoá, nên xem log trước khi ghi
  - Giới hạn: API trả `steps` thiếu, null hoặc rỗng thì không báo. Chưa biết GitHub có trả dạng này khi mất runner không; kiểm theo RUNBOOK 3.7
  - Giới hạn: run chạy trước khi bước có tên mới không được nhận ra, phải xem tay
  - Chưa chạy: đối chiếu tên job và tên bước với run thật của `agent.yml`
- Review độc lập (2026-12-23, phiên Claude Code, Opus, tại `df91ab1`). Người review đã viết #42 (usage `null` khi model không trả JSON, luật tên model) và `run_model.sh`, nên hai phần đó không tính là độc lập. Chưa tick AC nào
  - AC1: đạt với dữ liệu giả. Chưa kiểm với token thật
  - AC2: đạt một phần. Trong cùng tháng: dòng trùng bị bỏ qua, dòng thiếu được phát hiện và bổ sung đúng một lần. Còn hở ở hai mục "Giới hạn" đầu dưới đây
  - AC3: không đạt cho tới khi bản sửa ở mục sau vào `testing`. Claude 2.1.355 thật với server luôn trả 429 đã gọi 11 lần trong 175 giây rồi mới dừng với `quota`
  - Job bị huỷ, output trống (giả lập): thiếu usage của vòng nào thì `tokens` là `null`, không ra 0. Sổ cái không phân biệt được quá giờ với Owner bấm huỷ
  - Giới hạn, đang chờ quyết định: gate lấy khoá rồi bị huỷ hoặc quá giờ mà output `locked` trống thì `finalize` không chạy, và `reconcile.sh` không báo. Chưa chứng minh được GitHub bỏ output khi job quá giờ
    - Cập nhật 2026-12-23: phần `reconcile.sh` không báo đã được xử lý ở nhánh `fix/TASK-008-gate-reconcile`. Phần `finalize` không chạy vẫn như cũ.
  - Giới hạn, không sửa: `ledger.sh` chỉ tìm trùng trong file tháng của `.ts`, nên bổ sung tay cùng `run_id` và `attempt` với `.ts` khác tháng sẽ thành hai dòng
  - Giới hạn, không sửa: một dòng hỏng trong sổ làm `reconcile.sh` thoát 1 cho cả tháng và không nêu số dòng; `ledger.sh` vẫn ghi tiếp
  - Chưa kiểm: ghi sổ thật, artifact và tên job trên GitHub; OmniRoute có trả đúng 429 khi hết lượt không (mã khác thì ra `model_error`)

- Sửa AC3 (2026-12-23, nhánh `fix/TASK-008-no-retry`, tách từ nhánh của #56 nên merge sau #56; chờ phiên khác rà, vì người sửa cũng viết `run_model.sh`):
  - Đã đổi: `run_model.sh` đặt `CLAUDE_CODE_MAX_RETRIES=0`; thêm `tests/isolation/p2_retry.sh` và một bước trong job `isolation` của `ci.yml`, để nâng bản claude mà hành vi đổi thì CI đỏ
  - Trước khi sửa: 429 và 500 đều gọi 7 lần trong 60 giây. Sau khi sửa: mỗi loại một lần, thoát 10 và 12
  - Đánh đổi: lỗi mạng hoặc 5xx thoáng qua cũng làm run dừng, Owner gắn lại nhãn
  - Đã chạy trên macOS với claude thật. Chưa chạy trên Linux (CI)
### Đối chiếu AC (2026-12-23, chờ Supervisor quyết định)

Đọc từng test tại `testing` (`df91ab1`). Người lập bảng đã viết W008-3, nên bảng này không thay cho review độc lập. Mã ca A và D nằm ở [RUNBOOK mục 3](../RUNBOOK.md#3-thử-trên-github-thật).

| AC | Phần | Bằng chứng | Kết luận |
|---|---|---|---|
| AC1 | Tổng token khớp từng lần gọi | `finalize.bats:217`, `:334` | Đạt trong Bats; chờ ca D3, D7 |
| AC1 | Thiếu số liệu thì `null` | `usage.bats:23`, `:35`; `finalize.bats:225`, `:341` | Đạt trong Bats, trừ giới hạn đã ghi ở báo cáo W008-4: chạy lại lẻ `finalize` thì dòng attempt 2 có `tokens` 0 |
| AC2 | Một dòng cho mỗi `run_id` và `attempt` | `ledger.bats:52`, `:61`, `:70`; `finalize.bats:282` | Đạt trong Bats; chờ ca A5 |
| AC2 | Tìm và bổ sung dòng thiếu | `reconcile.bats:47`, `:131` | Đạt trong Bats; chờ RUNBOOK 3.7 |
| AC3 | Hết lượt thì `quota`, không gọi lại | `run_model.bats:60`, `workflow.bats:238`, `run_result.bats:42`, `finalize.bats:302` | Chờ Owner chốt Bats có đủ không |
| AC4 | Review độc lập | Chưa có ghi nhận review độc lập cho cả task (W008-4 bước 6) | Chưa đạt |
| AC4 | Bug hunt | Bug hunt thủ công, ghi ở trên | Đã làm |
