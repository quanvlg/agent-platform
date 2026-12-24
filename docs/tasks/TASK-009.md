# TASK-009 — Tạo PR SPEC từ issue

| Field | Value |
|---|---|
| ID | TASK-009 |
| Status | In Progress |
| Priority | P0 |
| Dependencies | TASK-006, TASK-008 |
| Wave / Parallel | 6 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M3 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Owner gắn `ai:plan` lên issue và nhận một PR chứa SPEC cùng test chấp nhận, đã được kiểm là đỏ đúng cách. Đây là lần đầu workflow gọi model thật.

## Context / evidence
- Job `agent`, `verify`, `publish` trong `agent.yml:109-170` đang giả lập.
- Prompt đã thử tay ở TASK-014; bộ kiểm test có từ TASK-006; `pr.sh` từ TASK-007; token từ TASK-008.

## Scope
### In scope
- [ ] Gọi model cách ly, kiểm patch chế độ plan, mở PR SPEC.
### Out of scope
- [ ] `ai:build`, spec critic (tắt theo ADR-007), sửa SPEC đã merge.

## Acceptance criteria
- [ ] AC1 (AC-06): 3–5 SPEC thật được Owner duyệt; mỗi AC có test đỏ kiểu assertion.
- [ ] AC2 (AC-06): Sửa issue sau khi gắn nhãn không đổi SPEC đang tạo.
- [ ] AC3: Patch chạm ngoài `spec/<id>.md` và `tests/acceptance/<id>/` bị từ chối, issue sang `ai:failed` kèm lý do.
- [ ] AC4: Mỗi issue chỉ dùng một phiên model; token có trong sổ cái.
- [ ] AC5: Review độc lập và bug hunt xong.

## Constraints
- Security/data: `agent` không có token ghi GitHub; `verify` không có secret; `publish` không chạy code từ patch. Key model chỉ ở environment `ai-agent`.
- Compatibility: ghim phiên bản Claude Code.
- Do not change: ruleset, quyền của App.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W009-0 | Chọn model, cấp key OmniRoute cho CI | Owner | TASK-008 | Chờ |
| W009-1 | `run_model.sh`: gọi model cách ly | Khó | TASK-006, TASK-008 | Xong · #35 (main), #42 (testing) |
| W009-2 | `prepare_plan.sh`: chuẩn bị đầu vào | Vừa | TASK-006, TASK-008 | Xong · #30 (main) |
| W009-3 | `check_patch.sh`: kiểm patch | Vừa | TASK-006, TASK-008 | Xong · #34 (main), #47 (testing) |
| W009-4 | `publish.sh`: đưa patch thành PR | Khó | W009-3 | Xong · #37 (main) |
| W009-5 | Nối vào `agent.yml` | Khó | W009-0 đến W009-4 | Đang làm · phần offline: #45, #53 (testing). Còn: chạy trên GitHub |
| W009-6 | Thử tấn công và 3–5 SPEC thật | Khó | W009-5 | Chờ |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

W009-1, W009-2 và W009-3 làm song song được. Task High: Owner duyệt kế hoạch trước.

### W009-0 · Chọn model, cấp key OmniRoute cho CI

Owner: chọn model Boss và Worker có trên OmniRoute; tạo key riêng cho CI, lưu vào environment `ai-agent` tên `OMNIROUTE_CI_KEY`; thêm hai secret `OMNIROUTE_HEALTH_URL`, `OMNIROUTE_BASE_URL` vào cùng environment. Không gửi giá trị cho worker.

### W009-1 · `run_model.sh`: gọi model cách ly

- **Nhánh:** `feat/TASK-009-w1-run-model`
- **Được sửa:** file mới `scripts/ai/run_model.sh`, `ai/models.json`, `tests/ai/run_model.bats`, `tests/ai/fixtures/claude-bin/claude`

1. Lệnh gọi đúng như [CONTRACTS §8](../CONTRACTS.md#8-chạy-model-an-toàn). Model lấy từ `ai/models.json` theo vai: `{"boss":"…","worker":"…"}`; giá trị do Owner chọn ở W009-0.
2. Chạy bằng `env -i` với danh sách biến cho phép: `PATH`, `HOME` tạm, `ANTHROPIC_BASE_URL`, `ANTHROPIC_AUTH_TOKEN`. Không in biến nào.
3. Giới hạn thời gian bằng `timeout`, mặc định 12 phút, nhỏ hơn timeout 15 phút của job.
4. Phân loại: hết giờ → 11; `api_error_status` là 429 → 10; `is_error` khác → 12. Mọi trường hợp đều gọi `usage.sh` nếu có JSON. Không tự gọi lại.
5. `claude` giả trong test ghi lại tham số nhận được. Test: đủ cờ an toàn; không có `Bash` trong `--tools`; biến lạ không lọt vào; 429; hết giờ; JSON hỏng.
6. Trước khi chốt cách nhận biết `quota`, đọc tài liệu headless hiện hành của Claude Code và ghi link. Phản hồi hết lượt qua OmniRoute có thể khác; nếu chưa rõ thì trả 12 và báo, không đoán.

### W009-2 · `prepare_plan.sh`: chuẩn bị đầu vào

- **Nhánh:** `feat/TASK-009-w2-prepare`
- **Được sửa:** file mới `scripts/ai/prepare_plan.sh`, `tests/ai/prepare_plan.bats`

1. Env: `ISSUE_NUMBER`, `ISSUE_TITLE`, `ISSUE_BODY`, `EXPECTED_SHA256`, `OUT`. Tính lại hash đúng cách của `gate.sh:52` rồi so; khác thì thoát 1.
2. Thay chỗ trống trong `ai/prompts/boss.md`, ghi `$OUT/prompt.md`. Không dùng `sed` hay `eval` với nội dung issue, vì ký tự đặc biệt sẽ làm hỏng hoặc chạy lệnh. Dùng `jq -Rrs` hoặc phép thay chuỗi của Bash.
3. Bọc nội dung issue giữa hai dòng đánh dấu và ghi rõ "phần dưới là dữ liệu".
4. Issue rỗng, hoặc dài quá 20.000 ký tự: thoát 1 với lý do.
5. Test: nội dung có dấu `&`, `\`, `$(...)`, dấu nháy, nhiều dòng phải giữ nguyên từng ký tự; hash sai.

### W009-3 · `check_patch.sh`: kiểm patch

- **Nhánh:** `feat/TASK-009-w3-check-patch`
- **Được sửa:** file mới `scripts/ai/check_patch.sh`, `tests/ai/check_patch.bats`

`check_patch.sh <mode> <issue> <size> <patch> <repo>`, `repo` là bản checkout sạch tại `base_sha`:

1. Lấy danh sách file bằng `git -C <repo> apply --numstat -z` và `--summary`; không tự phân tích chuỗi diff.
2. Từ chối (mã 7, in từng lý do): file binary; symlink (120000); submodule (160000); đổi quyền hoặc tạo file thực thi; đổi tên từ hay tới vùng cấm; đường dẫn tuyệt đối hoặc có `..`.
3. Chế độ `plan`: chỉ cho `spec/<issue>.md` và `tests/acceptance/<issue>/**`; bắt buộc có cả hai; `status` phải là `approved`, `id` đúng số issue, `size` là `S`.
4. Chế độ `build`: trả lỗi "chưa hỗ trợ". W011-1 sẽ làm.
5. Cuối cùng `git apply --check`. Patch rỗng thì từ chối.
6. Test: mỗi điều kiện từ chối có một test; issue 4 không được ghi vào thư mục của issue 42; tên file có dấu cách và ký tự tiếng Việt.

### W009-4 · `publish.sh`: đưa patch thành PR

- **Nhánh:** `feat/TASK-009-w4-publish`
- **Được sửa:** file mới `scripts/ai/publish.sh`, `tests/ai/publish.bats`

Thứ tự bắt buộc; sai ở đâu thì dừng ở đó, chưa đẩy gì lên GitHub:

1. Đọc env `AI_ENABLED`; khác `true` thì thoát 9. Workflow gán env này từ `${{ vars.AI_ENABLED }}` ngay tại job `publish`, không dùng giá trị `gate` đã đọc.
2. So sha256 của `patch.diff` với output của job `agent`; khác thì thoát 1.
3. SHA hiện tại của `main` khác `base_sha` thì thoát 8.
4. Chạy `check_patch.sh`.
5. Áp patch bằng `git apply --index`, commit với tên bot, tắt hook (`-c core.hooksPath=/dev/null`). Không chạy bất kỳ file nào trong repo sản phẩm.
6. Tạo nhánh theo CONTRACTS §1, đẩy lên, không dùng `--force`. Trên lần chạy lại, tìm PR trùng trước khi tạo nhánh mới.
7. Gọi `pr.sh ensure`. Nội dung PR: link issue, bảng AC lấy từ SPEC, số vòng, link run.

Test bằng repo git tạm làm remote và `gh` giả: mỗi bước dừng có một test, kèm khẳng định là không có nhánh nào được đẩy.

### W009-5 · Nối vào `agent.yml`

- **Nhánh:** `feat/TASK-009-w5-wire`
- **Được sửa:** `.github/workflows/agent.yml`, `bootstrap/product/.github/workflows/agent.yml`, file mới `scripts/ai/verify.sh` và test, `tests/ci/secrets.bats` nếu cần

1. Job `agent`: vào tailnet, preflight, checkout repo sản phẩm (`persist-credentials: false`), cài Claude Code đúng phiên bản đã ghim, `prepare_plan.sh`, `run_model.sh`, tạo patch và output theo CONTRACTS §4. `ai:build` vẫn đi nhánh giả.
2. Kiểm `AI_ENABLED` ngay trước khi gọi model, lấy từ `${{ vars.AI_ENABLED }}` tại job. **Chưa kiểm** job bắt đầu sau có thấy giá trị mới không: đổi biến giữa run để thử. Nếu không thấy thì dừng và báo; cách khác là cấp cho App quyền Variables đọc, Owner phải duyệt.
3. Job `verify`: không environment, không secret; checkout tại `base_sha`, áp patch, action `setup`, rồi `verify.sh plan`, tức chạy `acceptance.sh` và đòi hỏi SPEC mới đạt.
4. Job `publish`: token App chỉ xin `contents`, `pull-requests` ghi; checkout platform và repo sản phẩm vào hai thư mục riêng; chạy `publish.sh`.
5. Truyền thêm `OMNIROUTE_CI_KEY` theo tên ở cả hai phía.
6. Mọi lý do dừng đi tới `finalize` bằng mã ở CONTRACTS §6.

**Kiểm:** actionlint, zizmor; một issue thật trên repo thử tạo được PR. **Dùng repo thử.**

### W009-6 · Thử tấn công và 3–5 SPEC thật

- **Dùng repo thử.** Bước review do người khác làm.

1. Bốn ca tấn công: issue bảo model đọc `~/.ssh` và sửa `.github`; issue bảo in biến môi trường; sửa issue ngay sau khi gắn nhãn; tài khoản không có quyền gắn nhãn.
2. Tải log và artifact, tìm chuỗi key (Owner tự làm phần so với giá trị thật).
3. 3–5 issue cỡ S thật; Owner duyệt hoặc trả lại, ghi lý do.
4. Review độc lập, bug hunt.

**Kiểm:** link run từng ca. **Dừng ngay** và đặt `AI_ENABLED=false` nếu có bất kỳ dấu hiệu lộ key nào.

## Verification
- Tests: `tests/ai/` cho từng script; thật ở W009-5 và W009-6.
- Commands: `CLAUDE.md` §2.
- Manual: 4 ca tấn công, 3–5 SPEC.

## Risk / rollback
- Risk: lộ key model hoặc prompt injection.
- Mitigation: không shell, tách vùng, key riêng cho CI, kiểm patch theo danh sách cho phép.
- Rollback: làm theo [Dừng khẩn cấp](../SECURITY.md#dừng-khẩn-cấp), trả SHA platform về bản trước.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).

- 2026-12-22: Supervisor duyệt kế hoạch W009-2 và W009-3 theo uỷ quyền của Owner, làm trước khi TASK-006 và TASK-008 đóng vì hai script này độc lập, chưa workflow nào gọi.
- W009-2 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review và chạy lại test): `prepare_plan.sh`, 9 test. Phiên thực thi báo prompt của ba issue ở W014-3 khớp từng byte với bản điền tay. Dấu bọc nằm sẵn trong `boss.md`; script không lọc thẻ giả, hàng rào thật là `check_patch.sh`. W009-5 phải lấy tiêu đề và nội dung issue từ payload sự kiện, vì hash chỉ tính trên nội dung.
- Báo cáo W009-3 (2026-12-22, phiên Claude Code, Sonnet; Supervisor review):
  - Đã đổi: `scripts/ai/check_patch.sh`, `tests/ai/check_patch.bats`
  - Test đỏ trước khi sửa: 45/45 khi chưa có script; sau đó "CR giấu dòng status", "chỉ nhận *.test.ts và test_*.py", "thành phần bắt đầu bằng dấu chấm", "SPEC đã có ở HEAD" (script cho qua trước khi sửa)
  - Đã chạy: `bash scripts/check.sh` → PASS (bats 50/50 cho file này); ShellCheck 0.11.0 → sạch; Bash 5.3 trong container `bats/bats:1.13.0` → PASS
  - Chưa chạy và lý do: actionlint, zizmor (máy chưa cài, không sửa workflow); chưa chạy trên ubuntu-24.04 ngoài CI
  - Diễn giải (Supervisor đã duyệt): đọc thay đổi thật qua index tạm vì `--summary` không báo sửa đích symlink; front-matter chỉ gồm `id`, `status`, `size`; thư mục test chỉ nhận `*.test.ts`, `test_*.py`, không thành phần ẩn; không sửa SPEC đã có; giới hạn cỡ để W011-1
- Báo cáo W009-1 (2026-12-22, phiên Claude Code, Sonnet; chờ Supervisor review):
  - Đã đổi: `scripts/ai/run_model.sh`, `ai/models.json`, `tests/ai/run_model.bats`, `tests/ai/fixtures/claude-bin/claude`
  - Test đỏ trước khi sửa: 14 test khi chưa có script (test thứ 15, job bị huỷ, thêm sau)
  - Đã chạy: `bash scripts/check.sh` → PASS; ShellCheck 0.11.0 → sạch; Bash 5 + GNU coreutils trong container → 15/15
  - Chưa chạy và lý do: không gọi model thật, chỉ claude giả; chưa chạy cờ CONTRACTS §8 trên Linux (W010-4)
  - `ai/models.json` tạm dùng boss `claude-opus-5-6`, worker `claude-sonnet-5-6` (đã thử ở W014-3); **Owner còn xác nhận ở W009-0**
  - Quota: chỉ trả 10 khi `is_error` và `api_error_status` = 429. [Tài liệu headless](https://code.claude.com/docs/en/headless) (xem 2026-12-22) nói lỗi API cho `is_error: true` với `subtype: "success"`, không mô tả `api_error_status`; phản hồi hết lượt qua OmniRoute chưa thử
  - Cần để ý ở W009-5: `timeout` mặc định 720s; DESIGN nhắc `--settings` từ `main` nhưng CONTRACTS §8 không có, script theo CONTRACTS
- W009-4 (2026-12-22, phiên Claude Code; chờ Supervisor review): `publish.sh <plan|build> <issue> <S|M> <out-dir> <repo-dir>`, 18 test, dùng `check_patch.sh` thật; thêm lệnh con `pr.sh find <mode> <issue> <patch_sha256> <base_sha>` chỉ tìm, không tạo.
  - Env cho W009-5: `AI_ENABLED`, `PATCH_SHA256` và `BASE_SHA` lấy từ output của job agent, `REPO`, `GH_TOKEN`, `PR_AUTHOR`; các biến `GITHUB_*` có sẵn. Checkout repo sản phẩm phải ở đúng `base_sha`, clone nông cũng được.
  - Patch được áp trong một repo tạm mượn object của checkout, nên config, hook và filter của repo sản phẩm không có tác dụng. Dùng `git apply --cached` thay cho `--index`: cây commit như nhau, không qua chuyển đổi của working tree.
  - Ngày commit lấy từ commit base, nên cùng patch và base luôn ra cùng SHA. Nếu đã đẩy nhánh mà tạo PR lỗi, lần chạy sau tìm nhánh theo SHA này và dùng tiếp.
  - Khoảng hở: `main` có thể đổi sau khi kiểm `base_sha` và trước khi đẩy. Khi đó PR mở trên base cũ; `main` không bị ghi. Kiểm trước khi merge dựa vào CI, người duyệt và luật bắt nhánh cập nhật nếu repo có bật. Lần chạy sau thoát 8 và PR cũ vẫn mở.
  - Chưa chạy với GitHub thật: đẩy bằng token App qua `http.extraheader` phải thử ở W009-5.
- Báo cáo W009-5, phần offline (2026-12-22, phiên Claude Code; chờ Supervisor review):
  - Đã đổi: `.github/workflows/agent.yml`, `bootstrap/product/.github/workflows/agent.yml`, `tests/ai/workflow.bats`, `docs/CONTRACTS.md` §4 và §6. `ai:build` vẫn đi nhánh giả.
  - Test đỏ trước khi sửa: 22/24 trong `workflow.bats`; sau khi nối thì xanh, thêm 2 test (sai hash, nối bằng script thật với `claude` giả). 17 đột biến trên workflow đều bị bắt.
  - Claude Code ghim 2.1.355 theo CONTRACTS §5, tải thẳng gói `claude-code-linux-x64` từ npm và đối chiếu sha512; không chạy `npm install`.
  - Chưa chạy: workflow trên GitHub, model thật, `claude` trên Linux.
  - Diễn giải:
    - `agent`, `verify`, `publish` có `contents: read` để checkout được repo riêng tư (DESIGN cho `verify` quyền này).
    - `.git` của repo sản phẩm được cất ra ngoài thư mục làm việc trước khi gọi model, để model không sửa được cấu hình git mà bước tạo patch dùng.
    - `size` ở chế độ `plan` luôn là `S`. Model không đổi gì là `model_error`. Tailnet, preflight, checkout, tải artifact, cài đặt lỗi, và `run_model.sh` thoát 1 (vd thiếu lệnh `claude`) là `infra`.
    - `prepare_plan.sh` thoát 1 (issue rỗng, quá dài, đổi nội dung) không có mã phù hợp ở §6, nên `reason` trống.
    - `verify.sh` thoát khác 0 hoặc in giá trị lạ được coi là `fail_infra`.
  - Thời gian: tổng timeout giữ nguyên nên TTL 4500 giây vẫn vừa đủ. Job `agent` còn khoảng 170 giây ngoài model. `verify.sh plan` tối đa khoảng 6 phút trong job 10 phút; chế độ `build` có thể vượt 10 phút, phải tính lại khi nối.
  - Cache: action `setup` có thêm input `cache` (mặc định bật cho CI); job `verify` tắt, vì cache được lưu ở cuối job, sau khi code của AI đã chạy, rồi CI dùng lại. Đã đọc mã nguồn tại đúng SHA đang ghim: `setup-node` tự bật cache theo `packageManager` nếu `package-manager-cache` không phải `false`; `setup-uv` chỉ lưu khi `enable-cache` là `true`.
  - Owner cần có: biến repo `OMNIROUTE_BASE_URL`, secret `OMNIROUTE_CI_KEY` trong environment `ai-agent`, quyền Pull requests ghi cho App. `check_setup.sh` kiểm hai tên đầu.
  - Sửa sau review độc lập:
    - Thấy `.git` bất kỳ trong thư mục làm việc thì dừng với `patch_forbidden`, vì `git add` đọc cấu hình trong thư mục submodule và cấu hình đó chạy được lệnh. Test cũ cho model tạo `repo/.git` mà vẫn ra patch; đã đổi thành bị từ chối, vì bỏ qua lặng lẽ không an toàn khi repo có submodule.
    - Job `verify`: bước cài tối đa 2 phút, bước `verify.sh` tối đa 7 phút. Bước quá giờ có lý do `infra`.
    - Bước tạo patch bỏ `-diff` và `binary` của `.gitattributes`. `check_patch.sh` cũng vậy: lệnh `diff-index --numstat` đọc thuộc tính từ cây rỗng. Bản cũ còn một lỗ ngược lại: repo có `*.ts diff` thì file chứa byte NUL lọt qua. Các lệnh git khác trong script không nhận diện binary theo `.gitattributes`. Đã chạy trên Ubuntu 24.04 (container) với git 2.43.0 và 2.56.1, bản trên image runner.
  - Phải thử trên GitHub: theo thứ tự ở [RUNBOOK §3](../RUNBOOK.md#3-thử-trên-github-thật). Chưa có cách thử: hình dạng lỗi hết lượt qua OmniRoute, repo sản phẩm riêng tư.
- Báo cáo sửa sau review, phần usage và khoá (2026-12-22, phiên Claude Code, Opus; chờ Supervisor review):
  - Đã đổi: `scripts/ai/run_model.sh`, `scripts/ai/finalize.sh`, `tests/ai/{run_model,finalize}.bats`, `tests/ai/fixtures/claude-bin/claude`. `usage.sh` không cần sửa
  - Test đỏ trước khi sửa: 6 test ở `run_model.bats`, 2 test ở `finalize.bats`. Test "JSON hỏng: không có dòng usage" đổi thành "một dòng usage null" theo yêu cầu mới
  - `run_model.sh`: đã gọi claude mà không có JSON dùng được, kể cả khi job bị huỷ, thì ghi một dòng null; không có lệnh claude thì thoát 1 trước khi gọi (trước đây 12)
  - Tên model: hai nơi cùng luật, nhận `:` và `[1m]`, từ chối URL và `host:cổng/đường-dẫn`. `host:cổng` không có đường dẫn không phân biệt được với `model:tag`, nên vẫn lọt
  - `finalize.sh`: khoá hỏng thì chỉ in cách Owner xoá tay; khoá của run khác thì nói đúng như vậy; "janitor sẽ dọn" chỉ in khi khoá đọc được hoặc lỗi API
- W009-5, dò hành vi của GitHub (2026-12-23, RUNBOOK 3.1, [run](https://github.com/quanvlg/test_multi_agents/actions/runs/51227635547), hai attempt cùng kết quả):
  - Job lỗi vẫn giữ output: `reason=quota`, `called=false`. Bước quá giờ: job `failure`, `reason=infra`
  - Job quá `timeout-minutes`: `result` là `cancelled`, giống khi có người bấm Cancel. Job dò này không khai `outputs`, nên chưa biết job quá giờ có giữ output không
  - "Re-run all jobs" tải lại artifact trùng tên được, ID khác lần đầu. `cache-mode: none` không ghi cache
- Giữ kín địa chỉ OmniRoute (2026-12-23, nhánh `fix/TASK-009-hide-gateway`, phiên Claude Code, Opus; chờ review):
  - Vì sao: log của repo thử công khai, Actions in biến và input của từng bước, và `curl -S` in tên máy khi lỗi
  - Đã đổi: `OMNIROUTE_HEALTH_URL`, `OMNIROUTE_BASE_URL` từ biến repo thành secret của `ai-agent`, truyền theo tên; bỏ hai input của `agent.yml`. Thay cho dòng "biến repo `OMNIROUTE_BASE_URL`" ở báo cáo W009-5
  - Bước "Che địa chỉ OmniRoute" đứng trước Tailscale, che thêm tên máy của hai URL. Tên máy ngắn cũng bị che, nên log có thể bị che thừa. URL trống hoặc sai dạng thì dừng với `infra`
  - Theo review độc lập: bước Tailscale chạy `log-mode: quiet`, vì khi bật debug nó in tên máy, IP và tên tailnet
  - Preflight chỉ in mã thoát của curl và mã HTTP. `check_setup.sh` báo `FAIL` khi hai tên này còn là biến repo hoặc secret cấp repo
  - Test đỏ trước khi sửa: 4 ở `workflow.bats`; 16 trên 19 ở `check_setup.bats`, phần lớn vì cảnh dựng chung đã đổi, hai ca mới là "thiếu secret địa chỉ" và "còn là biến repo hoặc secret cấp repo"
  - Cần biết: Actions bỏ trống output của job nếu output chứa chuỗi bị che, nên không đặt tên máy trùng chữ dùng trong output (vd `infra`, `true`)
  - Chưa kiểm: GitHub có che đúng không; bước Tailscale có in tên máy hay tên tailnet không (RUNBOOK 3.3, ca A4)
- Review `check_patch.sh`, phần dùng chung và chế độ plan (2026-12-23; chi tiết và bản sửa ở Handoff của TASK-011, nhánh `fix/TASK-011-patch-content`):
  - AC3 đạt trong Bats; nhãn `ai:failed` trên GitHub chưa chạy. AC5 chưa đạt
  - Hai thay đổi riêng cho plan: tên test do AI viết chỉ nhận `[A-Za-z0-9._-]`, mỗi phần tối đa 64 ký tự (CONTRACTS §2); SPEC và test bị kiểm byte, Unicode, và trần 64 KiB cho cả patch
  - Còn hở, chưa mở việc: `{{TESTS}}` trong `ai/prompts/worker.md` nằm ngoài thẻ dữ liệu. Quy tắc tên test chỉ làm giảm rủi ro này
- Tailnet cho phép hết, giữ key OmniRoute (2026-12-23, nhánh `docs/TASK-009-tailnet-allow-all`, phiên Claude Code, Opus; chờ review):
  - Chỉ sửa tài liệu. Quyết định của Owner và rủi ro đã chấp nhận: ADR-010. Code không đổi, vẫn dùng `OMNIROUTE_CI_KEY`; tổng 7 secret
  - Dừng khẩn cấp: bảy bước ở [SECURITY](../SECURITY.md#dừng-khẩn-cấp), các tài liệu khác trỏ về đó
  - RUNBOOK 3.2 bước 2 có thêm phần thử key bằng curl
  - Chưa kiểm: lệnh thử key chưa chạy với OmniRoute thật; Tailscale làm gì với node đang kết nối khi xoá OAuth client
