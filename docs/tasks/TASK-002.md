# TASK-002: GĐ1 Nền: CI bắt buộc, ruleset, template repo sản phẩm

| Field | Value |
|---|---|
| ID | TASK-002 |
| Status | Ready |
| Milestone | M1 |
| Risk | Medium |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | [#1](https://github.com/quanvlg/agent-platform/pull/1), bypass: PR từ `feat/TASK-002-owner-bypass` |
| Priority | P0 |
| Dependencies | TASK-001, TASK-004 |
| Wave / Parallel | 2 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | macOS và GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |

## Goal
Dựng cổng chất lượng bắt buộc trước khi có agent: repo sản phẩm có `ci / ci-gate` (lint, type, test, độ phủ dòng thay đổi, test chấp nhận, zizmor), ruleset trên `main`, và template để bootstrap. Repo platform có CI riêng.

## Context / evidence
- Current behavior: mã đã viết ngày 2026-12-08, chưa chạy trên GitHub.
- Relevant files/modules (verified): `.github/workflows/product-ci.yml`, `.github/workflows/ci.yml`, `.github/actions/setup/action.yml`, `scripts/ci/acceptance.sh`, `scripts/admin/*.sh`, `bootstrap/`.
- Related docs / SPEC: `docs/DESIGN_v2.md` "Thứ tự triển khai" bước 1; `docs/ARCHITECTURE.md` ADR-002, ADR-004.

## Scope
### In scope
- [x] Reusable `product-ci.yml` với job `ci-gate`.
- [x] `scripts/ci/acceptance.sh`: test chấp nhận theo `status:` của SPEC.
- [x] CI của repo này (`ci.yml`): docs, shellcheck, actionlint, bats, zizmor.
- [x] Template repo sản phẩm, ruleset, script bootstrap/áp ruleset.
- [ ] CI mẫu dùng npm thay pnpm (Owner chốt ngày 2026-12-22): action setup, `product-ci.yml`, `acceptance.sh` và `bootstrap/product/`.
- [ ] Owner tạo repo, áp ruleset, tạo GitHub App (`README.md` "Cài đặt" GĐ1).

### Out of scope
- [ ] Mutation testing (GĐ6).
- [ ] Mọi thứ liên quan tới agent (TASK-003 trở đi).

## Acceptance criteria

Đối chiếu FR-01 / AC-01 trong [PROJECT](../PROJECT.md) và [ma trận kiểm thử](../TEST_STRATEGY.md#3-test-design).

- [ ] AC1 (AC-01): Trên repo sản phẩm thử, 5 PR thử trong `README.md` "Kiểm chứng trên GitHub" GĐ1 cho kết quả `ci / ci-gate` đúng như bảng.
- [ ] AC2: Ruleset chặn merge khi `ci-gate` đỏ hoặc thiếu lượt duyệt của code owner.
- [ ] AC3: `ci-gate` của repo platform xanh trên `main`.
- [x] AC4: `acceptance.sh` đúng với 10 kịch bản trong `tests/ci/acceptance.bats`.

## Constraints
- Security/data: action pin theo SHA; `permissions: {}` ở top-level; không nội suy `github.event.*` vào `run:`.
- Compatibility: runner `ubuntu-24.04`; `.tool-versions` của repo sản phẩm quyết định toolchain.
- Do not change: —

## Plan
1. [x] Viết workflow, action, script, template.
2. [x] Kiểm local: shellcheck, actionlint, zizmor, bats.
3. [ ] Owner push repo, làm các bước "Cài đặt" GĐ1.
4. [ ] Chạy các PR thử, ghi kết quả vào Handoff.

## Verification
- Tests to add/update: `tests/ci/acceptance.bats` (10 test).
- Commands (lấy từ `CLAUDE.md` §2): lint và unit tests.
- Manual/integration checks: bảng GĐ1 trong `README.md` "Kiểm chứng trên GitHub".

## Risk / rollback
- Risk: ruleset quá chặt làm Owner không merge được PR của chính mình (R-01).
- Mitigation: repo platform không bắt lượt duyệt; repo sản phẩm chờ quyết định R-01.
- Rollback: tắt ruleset (`enforcement: disabled`) hoặc revert PR.

## Handoff

**Điều kiện tiếp tục** · Đã đủ: M0 Done, repo thử và R-01 đã chốt, dùng npm. Bước đổi sang npm làm được ngay; bước ruleset cần Owner.

- 2026-12-17: PR #1 ban đầu đỏ vì zizmor online không truy cập được `__GH_OWNER__` trong file mẫu. Sửa bằng cách sinh mẫu rồi quét, ghim zizmor 1.33.1. Ba bước setup trong `product-ci.yml` bỏ qua rule `self-repository` vì cú pháp `$/` chưa kiểm chứng. `ci-gate` của PR #1 và #2 xanh.
- 2026-12-17, bypass (R-01): tách ruleset sản phẩm thành `ruleset.json` (PR và CI, không ai bypass) và `ruleset-review.json` (lượt duyệt, admin bypass qua PR). `apply_ruleset.sh` áp cả hai. Thêm `tests/admin/ruleset.bats`, 6 test: 2 đỏ trước khi sửa, sau đó 6/6 đạt với `gh` giả. Chưa áp lên GitHub. Khi thử AC2, dùng PR do App mở hoặc xác nhận GitHub yêu cầu bấm bypass.
- Repo thử `quanvlg/test_multi_agents` (public) cần: `.tool-versions`, `test:coverage`, một gói Python nhỏ và workflow gọi CI dùng chung đặt tên `platform-ci.yml`.
- 2026-12-22: repo thử dùng npm (`package-lock.json`), Node 26, đã có CI riêng `ci` (đang đỏ trên `main` tại `6aa03e5`) và `owner-ci-verifier` (job `e2-verify`, xanh). Đã áp ruleset tạm `main-protection` với `e2-verify`, đọc lại qua API thấy đủ 4 rule, chưa thử push. Owner chốt dùng npm.
- Changed files: xem "Relevant files". Đợt chuẩn hoá ngày 2026-12-13: đổi `ci-org.yml` → `product-ci.yml`; gộp `self-ci.yml` vào `ci.yml`; `acceptance.sh` dùng `find` thay `globstar` (chạy được với bash 3.2); thêm `cooldown` cho Dependabot (zizmor báo); shellcheck không quét file `.bats` nữa (bản cũ quét nên sẽ lỗi).
- Tests run + results: macOS, 2026-12-13. `bats tests/ci` 10/10 pass; shellcheck pass; actionlint 1.7.12 pass (cả workflow trong `bootstrap/`); zizmor 1.16.3 `--offline`: 0 finding.
- Not tested + reason: mọi thứ trên GitHub (repo chưa push). Đã gieo lỗi để thử: chưa làm cho `product-ci.yml`, vì không chạy local được.
- Bug hunt: không bắt buộc (Medium, khuyến nghị); chưa chạy.
- Assumptions / [TBD] còn mở: tên check của reusable job là `ci / ci-gate` (ruleset dựa vào tên này); actionlint trong CI chạy qua Docker.
- Remaining risks: phiên bản trong `.tool-versions` mẫu (node 26.14.0, pnpm 12.26.0, python 3.14.10, uv 0.13.13) lấy từ registry ngày 2026-12-08; repo sản phẩm thật có thể cần khác.
- Next action: agent nhận task và làm bước 1 trong DELIVERY_PLAN §8 (đổi mẫu sang npm).
- Human decision required: không còn. R-01 đã chốt ngày 2026-12-17.
