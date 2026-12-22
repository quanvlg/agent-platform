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
| Wave / Parallel | 3 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | macOS và GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |

## Goal
Có đủ khung vận hành trước khi gọi model: giao task bằng nhãn, mỗi lúc một task, khoá luôn được nhả, issue không kẹt ở `ai:running`, có công tắc tắt, mỗi run có một dòng sổ cái. Thử bằng job giả. Rủi ro High vì dùng token có quyền ghi GitHub và vào tailnet.

## Context / evidence
- Current behavior: chưa có workflow agent.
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
- [ ] Owner cấu hình environment, biến, nhánh `ledger` (`README.md` "Cài đặt" GĐ2).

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

## Plan
1. [x] Viết `gh` giả và test bats trước (40 test, tất cả đỏ khi chưa có script).
2. [x] Viết script tới khi test xanh; gieo 3 lỗi để chắc test bắt được.
3. [x] Viết workflow; kiểm bằng actionlint, zizmor.
4. [ ] Owner cấu hình (README GĐ2); chạy 8 kịch bản; kiểm 3 giả định.
5. [ ] Review độc lập (`/review-task TASK-003`) và bug hunt.

## Verification
- Tests to add/update: `tests/ai/{lock,gate,finalize,ledger,janitor}.bats`, `tests/ai/fixtures/gh`, `tests/ai/helper.bash`.
- Commands (lấy từ `CLAUDE.md` §2): lint và unit tests.
- Manual/integration checks: bảng GĐ2 trong `README.md` "Kiểm chứng trên GitHub".

## Risk / rollback
- Risk: GitHub không cho tạo `refs/locks/ai`; secret environment không đọc được trong reusable workflow; khoá kẹt nếu cả finalize lẫn janitor đều lỗi.
- Mitigation: `LOCK_REF` đổi được (dự phòng `heads/locks/ai` + ruleset chặn push); janitor độc lập với `AI_ENABLED`; có thể xoá ref bằng tay.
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
- Human decision required: duyệt quyền Actions: read cho App; duyệt ADR-003 (metadata khoá nằm trong commit).
