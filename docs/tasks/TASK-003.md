# TASK-003: GĐ2 Khoá và vận hành: khoá ref, gate, finalize, janitor, sổ cái

| Field | Value |
|---|---|
| ID | TASK-003 |
| Status | Blocked |
| Milestone | M2 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | [#2](https://github.com/quanvlg/agent-platform/pull/2) |
| Priority | P0 |
| Dependencies | TASK-002 |
| Wave / Parallel | 3 / Yes |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | macOS và GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |

## Goal
Có đủ khung vận hành trước khi gọi model: giao task bằng nhãn, mỗi lúc một task, khoá luôn được nhả, issue không kẹt ở `ai:running`, có công tắc tắt, mỗi run có một dòng sổ cái. Thử bằng job giả. Rủi ro High vì dùng token có quyền ghi GitHub và vào tailnet.

## Context / evidence
- Current behavior: mã đã ở `main`, chưa chạy trên repo sản phẩm.
- Relevant files/modules (verified): `scripts/ai/{common,lock,gate,finalize,ledger,janitor}.sh`, `.github/workflows/agent.yml`, `.github/workflows/janitor.yml`, `bootstrap/product/.github/workflows/{agent,janitor}.yml`, `tests/ai/`.
- Related docs / SPEC: `docs/DESIGN_v2.md` "Khoá và vòng đời task"; `docs/DOMAIN.md` BR-001..BR-010 và State transitions; `docs/ARCHITECTURE.md` ADR-003, ADR-005. Kế hoạch (plan mode) được Owner duyệt ngày 2026-12-08, mục "Giai đoạn 2".

## Scope
### In scope
- [x] `lock.sh` (acquire/inspect/release/release-stale) bằng ref `refs/locks/ai`.
- [x] `gate.sh`: nhãn, `AI_ENABLED`, quyền write, issue do OWNER viết, hash body, lấy khoá, đổi nhãn.
- [x] `finalize.sh`: nhả khoá trước, rồi nhãn kết quả, comment khi lỗi, sổ cái.
- [x] `ledger.sh`: append vào `ledger/YYYY-MM.jsonl`, thử lại khi xung đột.
- [x] `janitor.sh`: dọn khoá quá hạn và issue kẹt.
- [x] `agent.yml`: đối chiếu `platform_ref` qua OIDC; tailnet + preflight OmniRoute; agent/verify/publish giả.
- [x] `janitor.yml` + caller trong `bootstrap/product`.
- [ ] Script kiểm cài đặt; environment chỉ cho nhánh `main`; lịch janitor lệch khỏi đầu giờ (Owner duyệt ngày 2026-12-22).
- [ ] Owner tạo App, environment, biến, nhánh `ledger` (`README.md` "Cài đặt").

### Out of scope
- [ ] Gọi model, tạo PR (GĐ3–GĐ4).
- [ ] Tính chỉ số tuần từ sổ cái.

## Acceptance criteria

Đối chiếu FR-02 / AC-02 trong [PROJECT](../PROJECT.md) và [ma trận kiểm thử](../TEST_STRATEGY.md#3-test-design).

- [x] AC1: 40 test trong `tests/ai/` pass, phủ BR-001..BR-010 của `docs/DOMAIN.md`.
- [ ] AC2 (AC-02): Trên repo sản phẩm thử, 8 kịch bản GĐ2 trong `README.md` "Kiểm chứng trên GitHub" cho đúng kết quả mong đợi.
- [ ] AC3: Đã kiểm 3 giả định ở `docs/ARCHITECTURE.md` "Open questions" (ref ngoài `heads/`, secret environment trong reusable workflow, output khi step lỗi); kết quả ghi vào ARCHITECTURE.
- [ ] AC4: Review độc lập và bug hunt cho task High risk (`QUALITY_GATES.md` §2), kết quả ghi trong Handoff.

## Constraints
- Security/data: App token xin quyền hẹp theo từng job (`permission-*`); `verify` không có environment và không có secret; mọi giá trị sự kiện đi qua `env:`.
- Compatibility: script chạy được với bash 3.2 (macOS) và bash 5 (runner).
- Do not change: `docs/SECURITY.md` §0.

## Gói việc

Đọc [WORKER_GUIDE](WORKER_GUIDE.md) trước. Phần khoá, gate, finalize, janitor và sổ cái đã có mã; các gói dưới đây lo cài đặt và kiểm chứng thật.

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W003-1 | Cập nhật hướng dẫn cài đặt và lịch janitor | Dễ | TASK-002 | Xong · #13 (main) |
| W003-2 | Script kiểm cài đặt | Vừa | TASK-002 | Xong · #12 (main) |
| W003-3 | Tạo App, environment, Tailscale, biến | Owner | W003-1, W003-2 | Đang làm · Owner. Còn: GitHub App, Tailscale, 7 secret (gồm hai địa chỉ OmniRoute), PR cài `agent.yml` và `janitor.yml` |
| W003-4 | Chạy 8 kịch bản và kiểm 3 giả định | Vừa | W003-3 | Chờ |
| W003-5 | Review độc lập và bug hunt | Khó | W003-4 | Đang làm · review độc lập lần 1 xong (ghi ở TASK-007), đã sửa ở #32, #33 (main). Còn: bug hunt, review sau W003-4 |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

W003-1 và W003-2 làm song song được.

### W003-1 · Cập nhật hướng dẫn cài đặt và lịch janitor

- **Nhánh:** `docs/TASK-003-w1-setup`
- **Được sửa:** `README.md` mục "Cài đặt" GĐ2, `bootstrap/product/.github/workflows/janitor.yml`

1. README GĐ2 bước 1 và 2: thêm "Deployment branches and tags: Selected branches, chỉ `main`" cho cả hai environment. Nhờ đó workflow ở nhánh khác không đọc được secret.
2. README GĐ2: thêm câu "Không đặt các secret này ở cấp repo".
3. Mẫu `janitor.yml`: đổi cron thành `"7,22,37,52 * * * *"`. GitHub hay trễ lịch vào đầu giờ.
4. README: ghi rằng lịch có thể trễ và GitHub tắt lịch của repo public sau 60 ngày không hoạt động; cách bật lại là vào tab Actions, chọn `janitor`, bấm Enable hoặc Run workflow.

**Kiểm:** `bash scripts/check.sh`; link trong README không hỏng. Không cần viết test.

### W003-2 · Script kiểm cài đặt

- **Nhánh:** `feat/TASK-003-w2-check-setup`
- **Được sửa:** file mới `scripts/admin/check_setup.sh`, `tests/admin/check_setup.bats`
- **Đọc trước:** `scripts/admin/apply_ruleset.sh`, `tests/admin/ruleset.bats` (cách giả lập `gh`).
- **Vì sao:** cài thiếu một chỗ thì lỗi chỉ lộ khi chạy thật, và secret rỗng không báo lỗi.

1. Gọi: `check_setup.sh <owner/repo>`. Chỉ đọc, không sửa gì. In mỗi mục một dòng `PASS` hoặc `FAIL`, thoát 1 nếu có `FAIL`.
2. Kiểm bằng `gh api`:

   | Mục | Endpoint |
   |---|---|
   | Có `ai-publish` và `ai-agent` | `repos/R/environments` |
   | Mỗi environment chỉ cho nhánh `main` | `repos/R/environments/E/deployment-branch-policies` |
   | Đủ tên secret (API không trả giá trị) | `repos/R/environments/E/secrets` |
   | Secret đó **không** nằm ở cấp repo | `repos/R/actions/secrets` |
   | Có biến `AI_ENABLED`; địa chỉ OmniRoute **không** là biến | `repos/R/actions/variables` |
   | Có nhánh `ledger` | `repos/R/git/ref/heads/ledger` |
   | `main` có đủ 4 loại rule | `repos/R/rules/branches/main` |

3. Không in giá trị biến, vì URL là địa chỉ nội bộ.
4. Test tối thiểu: mọi thứ đủ; thiếu một secret; environment mở cho mọi nhánh; secret nằm ở cấp repo; thiếu nhánh `ledger`.

**Kiểm:** test đỏ trước, xanh sau; chạy thật trên repo thử in `FAIL` ở các mục chưa cài.
**Dừng khi:** API trả 403 dù `gh` đăng nhập bằng tài khoản admin.

### W003-3 · Tạo App, environment, Tailscale, biến

- **Người làm:** Owner, theo README "Cài đặt" GĐ1 bước 5 và GĐ2. Worker không nhận hay xem secret.
- Sau khi cài, mở PR trên repo thử thêm `agent.yml` và `janitor.yml` từ mẫu.

**Kiểm:** `scripts/admin/check_setup.sh quanvlg/test_multi_agents` in toàn `PASS`.

### W003-4 · Chạy 8 kịch bản và kiểm 3 giả định

- **Nhánh:** `docs/TASK-003-w4-evidence`. **Dùng repo thử.**
- **Được sửa:** `docs/ARCHITECTURE.md` mục "Open questions", Báo cáo trong file này
- **Đọc trước:** [README "Kiểm chứng trên GitHub"](../../README.md#kiểm-chứng-trên-github) bảng GĐ2.

1. Chạy kịch bản 1 trước. Nó kiểm luôn hai giả định: tạo được `refs/locks/ai`, và đọc được secret của environment.
2. Xem khoá khi đang chạy: `gh api repos/quanvlg/test_multi_agents/git/ref/locks/ai`. Sau khi xong phải nhận 404.
3. Chạy bảy kịch bản còn lại. Kịch bản đổi biến và tài khoản phụ do Owner thao tác.
4. Giả định thứ ba (output còn giữ khi bước sau lỗi): xem kịch bản làm gate lỗi sau khi đã khoá; `finalize` phải chạy và nhả khoá.
5. Ghi mỗi kịch bản: link run, nhãn cuối, khoá đã mất chưa, dòng sổ cái. Chuyển ba giả định thành "Verified" hoặc "Sai", kèm link.

**Kiểm:** đủ 8 link và 3 kết luận.
**Dừng khi:** khoá không tự mất. Không xoá ref; ghi lại trạng thái và báo Owner.

### W003-5 · Review độc lập và bug hunt

- **Người làm:** `claude-opus-5-6` ở phiên riêng, không phải người đã làm W003-2 hay W003-4.

1. Owner đọc và ghim phiên bản skill `bug-hunter` theo [RECOMMENDED](../RECOMMENDED.md) trước khi cài.
2. Chạy `/review-task TASK-003` và bug hunt trên `scripts/ai/`, `.github/workflows/{agent,janitor}.yml`.
3. Tự xác minh từng phát hiện bằng `file:line` và cách tái hiện. Lỗi đã biết ở TASK-007 thì chỉ dẫn link.

**Kiểm:** Handoff có số phát hiện đúng, sai và cách xử lý.

## Verification
- Tests to add/update: `tests/ai/{lock,gate,finalize,ledger,janitor}.bats`, `tests/ai/fixtures/gh`, `tests/ai/helper.bash`.
- Commands (lấy từ `CLAUDE.md` §2): lint và unit tests.
- Manual/integration checks: bảng GĐ2 trong `README.md` "Kiểm chứng trên GitHub".

## Risk / rollback
- Risk: GitHub không cho tạo `refs/locks/ai`; secret environment không đọc được trong reusable workflow; khoá kẹt nếu cả finalize lẫn janitor đều lỗi.
- Mitigation: `lock.sh` nhận `LOCK_REF` (dự phòng `heads/locks/ai` + ruleset chặn push), nhưng chưa workflow nào truyền: phải sửa cả `agent.yml` và `janitor.yml`; janitor độc lập với `AI_ENABLED`; có thể xoá ref bằng tay.
- Rollback: `AI_ENABLED=false`; xoá caller `agent.yml`/`janitor.yml` khỏi repo sản phẩm; `gh api -X DELETE repos/<owner>/<repo>/git/refs/locks/ai` (thao tác xoá: Owner duyệt theo `docs/SECURITY.md` §0).

## Handoff

**Điều kiện tiếp tục** · TASK-002 Done, Owner duyệt quyền App, cung cấp môi trường GĐ2 và bố trí review độc lập cùng bug hunt.

- Changed files: xem "Relevant files". Thêm vào `.github/workflows/ci.yml`: shellcheck quét `tests/ai/fixtures/gh`, actionlint quét workflow trong `bootstrap/`.
- Tests run + results: macOS 27.2, bash 3.2.57, bats 1.13.0 (`npx`), 2026-12-13: `tests/ai` 40/40 pass (đỏ 40/40 trước khi có script). Gieo lỗi: khoá bận không trả 3 → 2 test đỏ; bỏ kiểm TTL → 1 test đỏ; cho quyền read chạy → 1 test đỏ; khôi phục → 0 đỏ. shellcheck pass; actionlint 1.7.12 pass; zizmor 1.16.3 `--offline` 0 finding.
- Not tested + reason: mọi hành vi thật của GitHub API, Tailscale, OmniRoute, OIDC (chưa có repo; `gh` giả chỉ mô phỏng endpoint). Docker không chạy trên máy nên không thử được actionlint bản Docker như trong CI.
- Bug hunt (High, `docs/TEST_STRATEGY.md` §9): chưa chạy, cần làm trước khi đặt In Review.
- Assumptions / [TBD] còn mở: 3 giả định ở `docs/ARCHITECTURE.md` "Open questions"; GitHub App cần thêm quyền **Actions: read** cho janitor (chưa có trong phương án ban đầu); `OMNIROUTE_HEALTH_URL` (Owner).
- Remaining risks: release và janitor đọc rồi mới xoá, không nguyên tử. Khoảng hở chấp nhận được vì chỉ run giữ khoá và janitor (với khoá quá hạn) được xoá; xem đầu `lock.sh`. Janitor có thể đặt nhầm `ai:failed` nếu finalize nhả khoá đúng lúc janitor đang đọc (cửa sổ vài giây, mỗi 15 phút).
- Next action: Owner làm "Cài đặt" GĐ1 và GĐ2; chạy 8 kịch bản; `/review-task TASK-003`.
- Human decision required: không còn. Owner duyệt ADR-003 và quyền Actions: read ngày 2026-12-22.

- Báo cáo W003-2 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review):
  - Đã đổi: `scripts/admin/check_setup.sh`, `tests/admin/check_setup.bats`. Commit `b1b087f`. Làm trước khi TASK-002 đóng vì không trùng file.
  - Test đỏ trước khi sửa: 16/16 test mới. Sau đó `tests/admin` 22/22.
  - Đã chạy: chạy thật trên repo thử, thoát 1. PASS: secret cấp repo, rule main. FAIL: environment, nhánh deploy, secret environment, biến, nhánh ledger (chưa cài, đúng dự kiến).
  - Giới hạn: không kiểm secret cấp organization, giá trị rỗng của biến, tham số của rule. Có kiểm thêm `OMNIROUTE_CI_KEY` không nằm ở cấp repo.

- Báo cáo W003-1 (2026-12-22): README GĐ2 và lịch janitor, PR #13. Chưa mở giao diện GitHub để kiểm nhãn nút.

- W003-3 (2026-12-22, theo uỷ quyền của Owner): Supervisor đã tạo environment `ai-publish` và `ai-agent` (chỉ nhánh `main`), biến `AI_ENABLED=false`, nhánh `ledger`. `check_setup.sh` còn FAIL hai mục: 4 secret và biến `OMNIROUTE_HEALTH_URL`. Owner phải tự làm phần App, Tailscale và secret. Đổi `AI_ENABLED` thành `true` sau khi mọi mục PASS.

- W003-4, giả định thứ ba (2026-12-23): đúng. Workflow dò ở RUNBOOK 3.1, nhánh `probe/hanh-vi` của repo thử, [run](https://github.com/quanvlg/test_multi_agents/actions/runs/51227635547), hai attempt cùng kết quả: bước ghi output rồi lỗi thì job `failure` và job sau (`ket_qua`, đóng vai `finalize`) vẫn đọc được output. Hai giả định kia và 8 kịch bản chưa chạy.

- Bug hunt (2026-12-24, tại `9909498`, phiên Claude Code, claude-opus-5-6; bug-hunter v3.2.1, chỉ quét, tuần tự, không tra tài liệu qua mạng; Supervisor đã quyết từng điểm): `lock.sh`, `gate.sh`, `finalize.sh`, `ledger.sh`, `ledger_lib.sh`, `common.sh`. 3 phát hiện mức thấp, tái hiện trên file gốc với `gh` giả
  - `ledger_lib.sh:12`: bỏ ký tự xuống dòng bằng `gsub` của jq, thời gian tăng theo bình phương kích thước sổ cái tháng: 50, 200, 400 KB mất 0,7, 6,7, 22 giây (jq 1.8.1; chưa đo bản jq trên runner). `finalize` có hạn 5 phút. `gh` giả không ngắt dòng như GitHub nên test không thấy. Quyết định: sửa, ở nhánh `fix/TASK-003-ledger-speed`
  - `gate.sh:66`: "Re-run all jobs" khi khoá của lần chạy trước chưa được nhả thì comment "AI đang bận với task khác", dù khoá là của chính run đó. Không lấy nhầm khoá; chỉ sai lời báo. Quyết định: sửa lời báo, cùng nhánh trên
  - Bước "Lấy khoá" trong `agent.yml`: nội dung issue từ 128 KB trở lên thì Linux không khởi động được bước (`Argument list too long`); nhãn kích hoạt nằm lại, không có comment. Chưa thử trên GitHub. Quyết định: không sửa, là giới hạn. Cách gỡ: xoá nhãn `ai:plan` hoặc `ai:build` bằng tay, rút ngắn issue rồi gắn lại nhãn
  - Bị loại vì đã ghi ở TASK-007: gate lỗi trước khi có khoá thì nhãn kích hoạt nằm lại
  - Sự cố khi thử: lần chạy đầu trỏ sai đường dẫn nên gọi `gh` thật với token giả `fake`, đọc quyền ở repo ví dụ `o/r`. Mọi lượt bị 401, không ghi gì. Sau đó kiểm `command -v gh` trỏ vào bản giả trước mỗi lần thử
