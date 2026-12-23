# TASK-002: GĐ1 Nền: CI bắt buộc, ruleset, template repo sản phẩm

| Field | Value |
|---|---|
| ID | TASK-002 |
| Status | In Progress |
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
- [ ] Truyền secret của environment từ workflow gọi; báo lỗi khi hai SHA platform lệch nhau; dự án mẫu Python (Owner duyệt ngày 2026-12-22).
- [ ] Owner áp ruleset (`README.md` "Cài đặt" GĐ1). GitHub App chuyển sang TASK-003.

### Out of scope
- [ ] Mutation testing (GĐ6).
- [ ] Mọi thứ liên quan tới agent (TASK-003 trở đi).

## Acceptance criteria

Đối chiếu FR-01 / AC-01 trong [PROJECT](../PROJECT.md) và [ma trận kiểm thử](../TEST_STRATEGY.md#3-test-design).

- [x] AC1 (AC-01): Trên repo sản phẩm thử, 5 PR thử trong `README.md` "Kiểm chứng trên GitHub" GĐ1 cho kết quả `ci / ci-gate` đúng như bảng.
- [ ] AC2: Ruleset chặn merge khi `ci-gate` đỏ hoặc thiếu lượt duyệt của code owner.
- [ ] AC3: `ci-gate` của repo platform xanh trên `main`.
- [x] AC5: Workflow mẫu truyền đúng mọi secret mà workflow dùng chung khai báo; có test giữ điều này.
- [x] AC6: `platform_ref` khác SHA ở `uses` thì CI đỏ. Phần Python của CI chạy xanh trên dự án mẫu.
- [x] AC4: `acceptance.sh` đúng với 10 kịch bản trong `tests/ci/acceptance.bats`.

## Constraints
- Security/data: action pin theo SHA; `permissions: {}` ở top-level; không nội suy `github.event.*` vào `run:`.
- Compatibility: runner `ubuntu-24.04`; `.tool-versions` của repo sản phẩm quyết định toolchain.
- Do not change: —

## Gói việc

Đọc [WORKER_GUIDE](WORKER_GUIDE.md) trước. Chung cho mọi gói: thực hiện theo thứ tự bước, chạy `bash scripts/check.sh` trước khi nộp.

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W002-1 | Đổi mẫu CI từ pnpm sang npm | Dễ | — | Xong · #8 (main) |
| W002-2 | Truyền secret cho workflow dùng chung | Dễ | — | Xong · #9 (main). Secret thật thử ở W003-4 |
| W002-3 | Báo lỗi khi hai SHA platform lệch nhau | Vừa | W002-1, W002-2 | Xong · #10 (main) |
| W002-4 | Dự án mẫu Python trong CI platform | Vừa | W002-1 | Xong · #11 (main) |
| W002-5 | Đưa CI dùng chung vào repo thử | Vừa | W002-1 đến W002-4 | Xong · #22 (main), PR #20 của repo thử |
| W002-6 | Áp ruleset và chạy 5 PR thử | Owner + Dễ | W002-5 | Đang làm · #23, #24 (main). Còn: thử lượt duyệt của code owner bằng PR do App mở (AC2) |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

W002-1 và W002-2 làm song song được.

### W002-1 · Đổi mẫu CI từ pnpm sang npm

- **Nhánh:** `feat/TASK-002-w1-npm`
- **Được sửa:** `.github/actions/setup/action.yml`, `.github/workflows/product-ci.yml`, `scripts/ci/acceptance.sh` (dòng 14), `bootstrap/product/{.tool-versions,CODEOWNERS,AGENTS.md}`
- **Vì sao:** repo sản phẩm dùng npm; mẫu còn gọi pnpm nên CI sẽ hỏng.

1. `action.yml`: xoá dòng `echo "pnpm=..."` (39) và cả bước `pnpm/action-setup` (46–49).
2. `action.yml`, bước setup-node (55–56): `cache: npm`, và `cache-dependency-path: ${{ inputs.working-directory }}/package-lock.json`.
3. `action.yml`, bước cài (66–70): đổi tên thành `npm ci (không chạy lifecycle script)`, lệnh `npm ci --ignore-scripts`.
4. `action.yml`, cuối bước đọc `.tool-versions`: có `package.json` mà thiếu `package-lock.json` thì in `::error::Thiếu package-lock.json ở gốc repo` và `exit 1`.
5. `product-ci.yml` dòng 54–61: đổi `pnpm run` thành `npm run`.
6. `acceptance.sh` dòng 14: giá trị mặc định thành `npx --no -- vitest run`. `--no` khiến lệnh báo lỗi thay vì tự tải Vitest khi thiếu.
7. `bootstrap/product/`: bỏ dòng pnpm trong `.tool-versions`; đổi `/pnpm-lock.yaml` thành `/package-lock.json` trong `CODEOWNERS`; trong `AGENTS.md` đổi `pnpm workspace` thành `npm workspaces`, `pnpm run` thành `npm run`, `pnpm-lock.yaml` thành `package-lock.json`. Sửa câu mô tả ở dòng 3 của `action.yml`.

**Kiểm:** `grep -rn pnpm .github scripts bootstrap` không in gì. `tests/ci` đạt 10/10.
**Dừng khi:** có chỗ dùng pnpm ngoài danh sách trên, trừ `docs/SECURITY.md` (Owner sửa).

### W002-2 · Truyền secret cho workflow dùng chung

- **Nhánh:** `fix/TASK-002-w2-secrets`
- **Được sửa:** `bootstrap/product/.github/workflows/{agent,janitor}.yml`, `.github/workflows/{agent,janitor}.yml` (chỉ khối `secrets:` và chú thích của nó), file mới `tests/ci/secrets.bats`
- **Vì sao:** GitHub yêu cầu workflow gọi phải truyền secret của environment. Không truyền thì giá trị rỗng mà không báo lỗi ([ADR-005](../ARCHITECTURE.md#architecture-decisions)).

1. Tạo `tests/ci/secrets.bats`. Test này đang đỏ trên mã hiện tại (đã chạy thử 2026-12-22):
   ```bash
   #!/usr/bin/env bats
   ROOT="$BATS_TEST_DIRNAME/../.."
   @test "mau truyen du secret ma workflow dung chung khai bao" {
     for wf in agent janitor; do
       need="$(grep -oE 'secrets\.[A-Z_]+' "$ROOT/.github/workflows/$wf.yml" | sort -u)"
       have="$(grep -oE 'secrets\.[A-Z_]+' "$ROOT/bootstrap/product/.github/workflows/$wf.yml" | sort -u)"
       [ -n "$need" ]
       [ "$need" = "$have" ]
     done
   }
   ```
2. Trong mẫu `agent.yml`, thêm ở cuối, cùng cấp với `with:`:
   ```yaml
       secrets:
         APP_CLIENT_ID: ${{ secrets.APP_CLIENT_ID }}
         APP_PRIVATE_KEY: ${{ secrets.APP_PRIVATE_KEY }}
         TS_OAUTH_CLIENT_ID: ${{ secrets.TS_OAUTH_CLIENT_ID }}
         TS_OAUTH_SECRET: ${{ secrets.TS_OAUTH_SECRET }}
   ```
   Mẫu `janitor.yml` chỉ cần hai dòng `APP_*`.
3. Trong `.github/workflows/{agent,janitor}.yml` đổi `required: false` thành `required: true` cho các secret này, và sửa chú thích "caller không truyền" thành "caller phải truyền theo tên".
4. **Không** dùng `secrets: inherit`: cách đó đưa cả secret cấp repo vào.

**Kiểm:** test mới đỏ trước bước 2, xanh sau. CI (actionlint, zizmor) xanh.
**Dừng khi:** zizmor báo lỗi mới về secret. Không thêm `ignore`.

### W002-3 · Báo lỗi khi hai SHA platform lệch nhau

- **Nhánh:** `feat/TASK-002-w3-check-sha`
- **Được sửa:** `.github/workflows/{product-ci,janitor,agent}.yml`
- **Vì sao:** Dependabot chỉ sửa SHA sau `uses:`, không sửa `platform_ref`. Khi lệch, CI chạy workflow mới với script cũ mà không ai biết.

1. Thêm bước sau làm bước **đầu tiên** của job `ts`, `py`, `acceptance` trong `product-ci.yml` và job `janitor`. Trong `product-ci.yml` phải thêm `working-directory: .`, vì mặc định là `repo` chưa tồn tại.
   ```yaml
   - name: Đối chiếu platform_ref với SHA của workflow đang chạy
     env:
       JOB: ${{ toJSON(job) }}
       PLATFORM_REF: ${{ inputs.platform_ref }}
     run: |
       sha="$(jq -r '.workflow_sha // empty' <<<"$JOB")"
       if [[ "$sha" != "$PLATFORM_REF" ]]; then
         echo "::error::platform_ref ($PLATFORM_REF) khác SHA ở uses ($sha). Sửa cả hai cho giống nhau." >&2
         exit 1
       fi
   ```
2. Phải dùng `toJSON(job)`. Viết thẳng `job.workflow_sha` thì actionlint 1.7.12 đang ghim báo lỗi (đã thử).
3. Trong `agent.yml`, **giữ** cách so bằng OIDC hiện có. Chỉ thay khi bước mới đã chạy đúng trên GitHub và Owner đồng ý.

**Kiểm:** CI xanh. Hành vi thật được kiểm ở W002-5 (SHA khớp thì xanh, cố tình lệch thì đỏ).
**Dừng khi:** `workflow_sha` rỗng khi chạy thật; ghi lại link run.

### W002-4 · Dự án mẫu Python trong CI platform

- **Nhánh:** `test/TASK-002-w4-python-sample`
- **Được sửa:** thư mục mới `tests/fixtures/py-sample/`, `.github/workflows/ci.yml` (thêm một job và thêm vào `needs` của `ci-gate`)
- **Vì sao:** repo thử chỉ có TypeScript. Phần Python của platform cần có nơi chạy thật.

1. Tạo dự án nhỏ: `.tool-versions` (chép python và uv từ `bootstrap/product/.tool-versions`), `pyproject.toml` có ruff, pyright strict, pytest, pytest-cov; một module và một unit test. Chạy `uv lock`, commit `uv.lock`.
2. Thêm `spec/1.md` với `status: approved` và `tests/acceptance/1/test_a.py` đang đỏ đúng cách, theo [CONTRACTS §2](../CONTRACTS.md#2-spec-và-test-chấp-nhận).
3. Thêm job `python-sample` vào `ci.yml`: checkout; gọi `./.github/actions/setup` với `working-directory: tests/fixtures/py-sample`; chạy đúng các lệnh Python ở job `py` của `product-ci.yml`; rồi chạy `../../../scripts/ci/acceptance.sh`. Đặt `permissions: contents: read` và `timeout-minutes: 10`.
4. Thêm `python-sample` vào `needs` của `ci-gate`. Đọc cách `ci-gate` kiểm kết quả để job mới cũng bắt buộc xanh.

**Kiểm:** job xanh. Trên một commit tạm, đổi `spec/1.md` thành `status: done` thì job phải đỏ; ghi link run rồi bỏ commit đó.
**Dừng khi:** zizmor báo lỗi về action cục bộ.

### W002-5 · Đưa CI dùng chung vào repo thử

- **Nhánh:** `feat/platform-ci` trên `quanvlg/test_multi_agents`. **Dùng repo thử.**
- **Được sửa:** chỉ trong repo thử: `.tool-versions`, `package.json`, `package-lock.json`, `vitest.config.*` nếu cần, `.github/workflows/platform-ci.yml`, `spec/_TEMPLATE.md`, `tests/acceptance/.gitkeep`
- **Đọc trước:** `package.json` và `.github/workflows/ci.yml` của repo thử.

1. Lấy SHA mới nhất trên `main` của platform: `git rev-parse origin/main`.
2. **Không** chạy `bootstrap_product.sh` thẳng vào repo thử. Script sẽ thêm `agent.yml` và `janitor.yml`; khi chưa có secret, janitor lỗi mỗi 15 phút. Sinh ra thư mục tạm rồi chép các file cần:
   ```sh
   git init -q /tmp/render && bash scripts/admin/bootstrap_product.sh quanvlg <SHA> /tmp/render
   ```
3. Chép `ci.yml` đã sinh thành `platform-ci.yml` và đổi dòng `name:` thành `platform-ci`. Giữ job id là `ci` để check vẫn tên `ci / ci-gate`. Không đụng `ci.yml` và `owner-ci-verifier.yml` cũ.
4. `.tool-versions` chỉ cần `nodejs`, cùng dòng 26 với `.nvmrc`.
5. Thêm devDependency `@vitest/coverage-v8` cùng phiên bản chính với `vitest`, và script:
   ```json
   "test:coverage": "vitest run --exclude '**/*.{int,conc}.test.ts' --exclude 'tests/acceptance/**' --coverage --coverage.reporter=lcov"
   ```
   Chạy `npm install` để cập nhật lockfile. Kiểm `coverage/lcov.info` được tạo và thư mục `coverage/` nằm trong `.gitignore`.
6. Mở PR. Khi `ci / ci-gate` xanh, thử một commit tạm có `platform_ref` sai: các job phải đỏ với thông báo của W002-3. Trả lại giá trị đúng.

**Kiểm:** link PR có `ci / ci-gate` và `e2-verify` đều xanh; link run đỏ của bước 6.
**Dừng khi:** `format:check`, `lint` hoặc `typecheck` của repo thử đỏ vì code có sẵn. Không tự sửa code đó.

### W002-6 · Áp ruleset và chạy 5 PR thử

- **Người làm:** Owner làm bước 1 và 4; worker làm phần còn lại. **Dùng repo thử.** Không cần viết test.

1. Owner chạy, sau khi PR của W002-5 đã merge và check đã xanh:
   ```sh
   scripts/admin/apply_ruleset.sh quanvlg/agent-platform platform
   scripts/admin/apply_ruleset.sh quanvlg/test_multi_agents product
   ```
2. Worker mở lần lượt 5 PR trong [README "Kiểm chứng trên GitHub"](../../README.md#kiểm-chứng-trên-github), nhánh `test/ac01-1` đến `test/ac01-5`, mỗi PR một thay đổi nhỏ.
3. Ghi vào Báo cáo: link PR, kết quả mong đợi, kết quả thật.
4. Owner thử merge PR đỏ và xác nhận GitHub chặn, rồi đóng các PR thử.

**Kiểm:** cả 5 PR đúng như bảng. **Dừng khi:** một PR đáng ra đỏ lại xanh; đó là lỗi của CI, không phải của PR.

## Verification
- Tests to add/update: `tests/ci/acceptance.bats` (10 test).
- Commands (lấy từ `CLAUDE.md` §2): lint và unit tests.
- Manual/integration checks: W002-6, bảng GĐ1 trong `README.md` "Kiểm chứng trên GitHub".

## Risk / rollback
- Risk: ruleset quá chặt làm Owner không merge được PR của chính mình (R-01).
- Mitigation: repo platform không bắt lượt duyệt; repo sản phẩm chờ quyết định R-01.
- Rollback: tắt ruleset (`enforcement: disabled`) hoặc revert PR.

## Handoff

**Điều kiện tiếp tục** · Đã đủ: M0 Done, repo thử và R-01 đã chốt, dùng npm. Bước đổi sang npm làm được ngay; bước ruleset cần Owner.

- 2026-12-17: PR #1 ban đầu đỏ vì zizmor online không truy cập được `__GH_OWNER__` trong file mẫu. Sửa bằng cách sinh mẫu rồi quét, ghim zizmor 1.33.1. Ba bước setup trong `product-ci.yml` bỏ qua rule `self-repository` vì cú pháp `$/` chưa kiểm chứng. `ci-gate` của PR #1 và #2 xanh.
- 2026-12-17, bypass (R-01): tách ruleset sản phẩm thành `ruleset.json` (PR và CI, không ai bypass) và `ruleset-review.json` (lượt duyệt, admin bypass qua PR). `apply_ruleset.sh` áp cả hai. Thêm `tests/admin/ruleset.bats`, 6 test: 2 đỏ trước khi sửa, sau đó 6/6 đạt với `gh` giả. Chưa áp lên GitHub. Khi thử AC2, dùng PR do App mở hoặc xác nhận GitHub yêu cầu bấm bypass.
- Repo thử `quanvlg/test_multi_agents` (public) cần: `.tool-versions`, `test:coverage` và workflow gọi CI dùng chung đặt tên `platform-ci.yml`.
- 2026-12-22: repo thử dùng npm (`package-lock.json`), Node 26, đã có CI riêng `ci` (đang đỏ trên `main` tại `6aa03e5`) và `owner-ci-verifier` (job `e2-verify`, xanh). Đã áp ruleset tạm `main-protection` với `e2-verify`, đọc lại qua API thấy đủ 4 rule, chưa thử push. Owner chốt dùng npm.
- Changed files: xem "Relevant files". Đợt chuẩn hoá ngày 2026-12-13: đổi `ci-org.yml` → `product-ci.yml`; gộp `self-ci.yml` vào `ci.yml`; `acceptance.sh` dùng `find` thay `globstar` (chạy được với bash 3.2); thêm `cooldown` cho Dependabot (zizmor báo); shellcheck không quét file `.bats` nữa (bản cũ quét nên sẽ lỗi).
- Tests run + results: macOS, 2026-12-13. `bats tests/ci` 10/10 pass; shellcheck pass; actionlint 1.7.12 pass (cả workflow trong `bootstrap/`); zizmor 1.16.3 `--offline`: 0 finding.
- Not tested + reason: mọi thứ trên GitHub (repo chưa push). Đã gieo lỗi để thử: chưa làm cho `product-ci.yml`, vì không chạy local được.
- Bug hunt: không bắt buộc (Medium, khuyến nghị); chưa chạy.
- Assumptions / [TBD] còn mở: tên check của reusable job là `ci / ci-gate` (ruleset dựa vào tên này); actionlint trong CI chạy qua Docker.
- Remaining risks: phiên bản trong `.tool-versions` mẫu (node 26.14.0, pnpm 12.26.0, python 3.14.10, uv 0.13.13) lấy từ registry ngày 2026-12-08; repo sản phẩm thật có thể cần khác.
- Next action: giao W002-1 và W002-2.
- Human decision required: không còn. R-01 đã chốt ngày 2026-12-17.

- Báo cáo W002-1 (2026-12-22, claude-sonnet-5-6):
  - Đã đổi: `.github/actions/setup/action.yml`, `.github/workflows/product-ci.yml`, `scripts/ci/acceptance.sh`, `bootstrap/product/{.tool-versions,CODEOWNERS,AGENTS.md}`
  - Test đỏ trước khi sửa: không có, gói không yêu cầu test mới.
  - Đã chạy: `grep -rn pnpm .github scripts bootstrap` → không in gì. `LC_ALL=C npx --yes bats@1.13.0 tests/ci` → 10/10 pass. `bash scripts/check.sh` → progress, whitespace, bats-admin, bats-ai, bats-ci PASS; shellcheck, actionlint, zizmor SKIP (chưa cài công cụ). Script bước "Đọc .tool-versions" chạy tay trong thư mục tạm: chỉ Python → rc 0; có `package.json` thiếu lockfile → `::error::`, rc 1; đủ lockfile → rc 0. `npx --no -- vitest run` ở thư mục trống → rc 1, không tự tải.
  - Chưa chạy và lý do: shellcheck, actionlint, zizmor (chưa cài, CI sẽ chạy); action và workflow trên GitHub (chưa push, kiểm ở W002-5).
  - Điều bất thường hoặc cần quyết định: `docs/SECURITY.md` còn nhắc `pnpm install` (Owner sửa); `owner-review/1-mvp/03-cai-dat.md` dòng 3 còn ghi mẫu dùng pnpm, ngoài phạm vi gói.

- Báo cáo W002-2 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review):
  - Đã đổi: `.github/workflows/{agent,janitor}.yml`, `bootstrap/product/.github/workflows/{agent,janitor}.yml`, `tests/ci/secrets.bats`. Commit `023f816`.
  - Test đỏ trước khi sửa: `mau truyen du secret ma workflow dung chung khai bao`.
  - Đã chạy: `tests/ci` 11/11; actionlint 1.7.12 và zizmor 1.33.1 `--offline` trên `.github` không báo lỗi.
  - Chưa chạy và lý do: hành vi thật trên GitHub (chưa push). Secret của environment có tới được job dùng chung hay không: kiểm ở W003-4.

- Báo cáo W002-3 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review):
  - Đã đổi: `.github/workflows/{product-ci,janitor}.yml`. `agent.yml` giữ cách so bằng OIDC. Commit `ba5f2cd`.
  - Đã chạy: đoạn `run:` với JOB giả: khớp thoát 0, lệch thoát 1, thiếu `workflow_sha` thoát 1. `tests/ci` 11/11; actionlint 1.7.12 và zizmor 1.33.1 `--offline` trên `.github` không báo lỗi.
  - Chưa chạy và lý do: giá trị thật của `job.workflow_sha` (kiểm ở W002-5).

- Báo cáo W002-4 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review):
  - Đã đổi: `tests/fixtures/py-sample/`, `.github/workflows/ci.yml`. Commit `f3f35de` và một commit thêm `zizmor: ignore[self-repository]`.
  - Quyết định: Owner duyệt dòng ignore ngày 2026-12-22. Cú pháp `$/` làm zizmor xanh nhưng actionlint 1.7.12 báo lỗi.
  - Đã chạy: ruff, pyright, pytest đạt; `acceptance.sh` thoát 0 khi `approved`, thoát 1 khi `done`; actionlint và zizmor 1.33.1 `--offline` trên `.github` không báo lỗi. Máy dùng Python 3.14.9 và uv 0.13.12, thấp hơn bản ghim một bản vá.
  - Trên GitHub (bổ sung 2026-12-23): job xanh ở PR #11; commit tạm `1591c62` đổi SPEC thành `done` thì job đỏ, `SPEC đã done nhưng test chấp nhận đỏ`: [run](https://github.com/quanvlg/agent-platform/actions/runs/51037505149).

- Báo cáo W002-5 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review): PR quanvlg/test_multi_agents#20, chưa merge.
  - `job.workflow_sha` có giá trị thật và khớp SHA ghim. SHA lệch thì `ts`, `py`, `acceptance` đỏ đúng thông báo: [run](https://github.com/quanvlg/test_multi_agents/actions/runs/51040256625).
  - Sửa thêm: Vitest và `tsconfig.json` của repo thử không gồm `tests/acceptance`, nên test chấp nhận không chạy hoặc trượt lint.
  - **Còn chặn:** `ci / ci-gate` đỏ vì zizmor báo 2 action chưa ghim SHA trong `owner-ci-verifier.yml`. File này ghi "Owner quản lý; Worker không được sửa", chờ Owner cho phép.
  - Có sẵn từ trước: `npm audit` trên repo thử báo cross-spawn (critical), dompurify (high), minimatch (low). Độ phủ chỉ tính file mà unit test nạp.

- Lỗi phát hiện khi chạy W002-5 (2026-12-22): `ci-gate` trong `product-ci.yml` dùng `not(...)`, jq không có hàm này, nên cổng luôn đỏ ở mọi repo sản phẩm. Trước đó bị zizmor đỏ che mất. Đã sửa, thêm `tests/ci/product_gate.bats` chạy đúng đoạn mã trong workflow (4 test, đỏ trước khi sửa).
- 2026-12-22: Owner cho phép ghim hai action trong `owner-ci-verifier.yml` theo SHA và merge PR #20 của repo thử khi `ci / ci-gate` và `e2-verify` xanh.
- W002-5 xong: PR quanvlg/test_multi_agents#20 merge tại `3938e00`, `ci / ci-gate` và `e2-verify` xanh.
- Báo cáo W002-6 bước 2 và 3 (2026-12-22, phiên Claude Code; Supervisor đối chiếu lại trên GitHub): cả 5 PR thử đúng bảng, còn mở để Owner thử merge.

| PR thử | Mong đợi | Thật |
|---|---|---|
| [#21](https://github.com/quanvlg/test_multi_agents/pull/21) sạch, có test | xanh | xanh |
| [#22](https://github.com/quanvlg/test_multi_agents/pull/22) lỗi lint | đỏ | đỏ ở `ts` |
| [#23](https://github.com/quanvlg/test_multi_agents/pull/23) code không có test | đỏ | đỏ ở `coverage` |
| [#24](https://github.com/quanvlg/test_multi_agents/pull/24) chèn mẫu trong `run:` | đỏ | đỏ ở `zizmor` |
| [#25](https://github.com/quanvlg/test_multi_agents/pull/25) test chấp nhận xanh sẵn | đỏ | đỏ ở `acceptance` |

- Còn lại của TASK-002: áp ruleset và thử merge PR đỏ (AC2), CI `main` sau khi áp (AC3).
- 2026-12-22: Owner cho phép, Supervisor áp ruleset bằng `apply_ruleset.sh`, đọc lại qua API thấy đủ rule. `agent-platform`: `main-protection` (`30217098`, check `ci-gate`). `test_multi_agents`: `main-protection` (`30190757`, check đổi từ `e2-verify` sang `ci / ci-gate`) và `main-review` (`30217101`, 1 lượt duyệt, admin bypass qua PR). Các PR thử chuyển sang `BLOCKED`.
- Còn lại: Owner thử merge PR đỏ #22 (AC2). Repo thử chưa có `CODEOWNERS`, nên phần "lượt duyệt của code owner" chưa được kiểm; thêm file này cùng PR cài `agent.yml` ở W003-3.
- Thử thật W006-2: PR #26 (đỏ kiểu assertion) có `ci / ci-gate` xanh; PR #27 (import hỏng) đỏ với lý do `(error) không được phép khi approved`.

- 2026-12-22, theo uỷ quyền của Owner: Supervisor thử merge PR đỏ #22 của repo thử. Merge thường và merge với quyền admin đều bị từ chối (`Required status check "ci / ci-gate" is failing`), `main` không đổi. Đã đóng 7 PR thử. AC2 còn thiếu phần code owner, chờ `CODEOWNERS`.

- 2026-12-22, repo thử: đã merge #28 (vá npm audit; `fetch-depth: 0` để gitleaks quét đủ commit của PR), #30 (test tích hợp lấy giờ hai lần nên lúc xanh lúc đỏ), #29 (`CODEOWNERS`). Supervisor merge bằng quyền bypass lượt duyệt của Owner, theo uỷ quyền; mọi check đều xanh. Phần code owner của AC2 còn cần một PR do tài khoản khác Owner mở, nên chờ GitHub App.

- 2026-12-23, bằng chứng cho AC3, chờ Supervisor kết luận: `ci-gate` xanh trên `main` tại `c460150` (merge #40), sau khi áp ruleset: [run](https://github.com/quanvlg/agent-platform/actions/runs/51078633678). Nhánh `testing` thêm ở #41, chưa vào `main`.

- Báo cáo `check.sh` quét zizmor giống CI (2026-12-23, nhánh `fix/TASK-002-check-zizmor`, phiên Claude Code; chờ Supervisor review):
  - Đã đổi: `scripts/check.sh`. Mục `zizmor` quét `.github`, rồi sinh mẫu bằng `bootstrap_product.sh` vào thư mục tạm và quét bản sinh, như job `zizmor` trong `ci.yml`. Lượt nào lỗi thì mục này FAIL.
  - Đỏ trước khi sửa: tại `19569ec`, `check.sh` báo `FAIL zizmor (mã 14)` với 3 lỗi `unpinned-uses` ở mẫu còn `__PLATFORM_SHA__`, trong khi CI xanh.
  - Đã chạy trên WSL2 (Ubuntu 26.04, zizmor 1.33.1): `check.sh` đầy đủ, mọi mục PASS. Thử `check.sh` trên bản sao, với `npx` giả để bỏ qua Bats: bản sạch PASS; action chưa ghim SHA trong mẫu FAIL; trong `.github` FAIL; `bootstrap_product.sh` thoát 5 thì FAIL; thiếu zizmor thì SKIP.
  - Chưa có test tự động cho `check.sh`; các ca trên thử tay. Không chạy bug-hunter.
  - Khác CI: máy quét `.github` bằng `--offline`, CI quét có mạng.
  - Còn lại, chờ Owner: lệnh lint ở `CLAUDE.md` §2 vẫn quét thẳng mẫu nên sẽ đỏ.
