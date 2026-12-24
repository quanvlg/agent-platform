# TASK-011 — Publish PR code

| Field | Value |
|---|---|
| ID | TASK-011 |
| Status | In Progress |
| Priority | P0 |
| Dependencies | TASK-010 |
| Wave / Parallel | 8 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M4 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Patch đã đạt kiểm tra trở thành một PR code đúng phạm vi, SPEC chuyển từ `approved` sang `done` ngay trong PR đó, và khoá được nhả trước khi Owner review.

## Context / evidence
- `publish.sh` và `check_patch.sh` đã có cho chế độ plan (TASK-009).
- Danh sách vùng cấm: [DESIGN_v2 "Kiểm patch ở publish"](../DESIGN_v2.md#kiểm-patch-ở-publish).

## Scope
### In scope
- [ ] Kiểm patch build, giới hạn cỡ S, đổi trạng thái SPEC, mở PR code.
### Out of scope
- [ ] Tự merge, reviewer AI, cỡ M.

## Acceptance criteria
- [ ] AC1 (AC-07): Chỉ patch đã qua `verify` được mở PR; SHA lệch, AI bị tắt hoặc patch cấm thì không có nhánh và không có PR.
- [ ] AC2 (AC-07): Trong PR, SPEC chỉ khác bản đã duyệt đúng giá trị `status`; test chấp nhận không đổi.
- [ ] AC3 (AC-07): `ci / ci-gate` xanh trên PR; Owner merge được sau khi khoá đã nhả.
- [ ] AC4: Review độc lập và bug hunt xong.

## Constraints
- Security/data: job `publish` không cài thư viện, không chạy code của repo sản phẩm.
- Compatibility: ruleset đòi nhánh cập nhật với `main`.
- Do not change: logic chế độ plan đang chạy tốt.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W011-1 | `check_patch.sh` chế độ build | Vừa | TASK-009 | Xong · #36 (main) |
| W011-2 | `publish.sh` chế độ build | Khó | W011-1, TASK-010 | Xong · #43 (testing) |
| W011-3 | Nối vào workflow và chạy đủ ca | Khó | W011-2 | Đang làm · phần offline: #51 (testing). Còn: sáu ca trên GitHub |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

Task High: Owner duyệt kế hoạch trước.

### W011-1 · `check_patch.sh` chế độ build

- **Nhánh:** `feat/TASK-011-w1-check-build`
- **Được sửa:** `scripts/ai/check_patch.sh`, `tests/ai/check_patch.bats`

1. Cấm: `spec/**`, `tests/acceptance/**`, `.github/**`, `.claude/**`, `.mcp.json`, `CLAUDE.md`, `AGENTS.md`, `CODEOWNERS`, `.tool-versions`, `scripts/**`, `tools/**`, `ai/**`, `package.json`, `package-lock.json`, `pyproject.toml`, `uv.lock` ở **mọi** thư mục; và cấu hình chạy test hoặc lint như `vitest.config.*`, `eslint.config.*`, `tsconfig*.json`, `conftest.py`, `.npmrc`.
2. So tên không phân biệt hoa thường, để `.GitHub/` không lọt.
3. Giới hạn cỡ S gồm cả thay đổi trạng thái SPEC: tối đa 5 file và 150 dòng thêm cộng xoá. Script trừ sẵn 1 file và 2 dòng cho SPEC.
4. Mỗi mục cấm có một test; thêm test ở đúng ngưỡng và quá ngưỡng một đơn vị.

**Dừng khi:** một issue hợp lệ ở TASK-014 không thể qua danh sách này. Ghi lại để Owner cân nhắc, không tự nới.

### W011-2 · `publish.sh` chế độ build

- **Nhánh:** `feat/TASK-011-w2-publish-build`
- **Được sửa:** `scripts/ai/publish.sh`, `tests/ai/publish.bats`

1. Giữ nguyên thứ tự kiểm ở W009-4.
2. Sau khi áp patch, platform tự đổi dòng `status: approved` thành `status: done` trong front-matter của SPEC đích. Chỉ đổi giá trị, giữ chú thích cùng dòng.
3. Trước khi commit, kiểm bằng `git diff --cached`: SPEC khác đúng một dòng; `tests/acceptance/` không đổi; các file còn lại trùng danh sách trong patch.
4. Nội dung PR: link issue và SPEC, bảng AC đạt, số vòng, link run.
5. Test: từng điều kiện dừng; SPEC có hai dòng chứa chữ `status`; chạy lại không tạo PR thứ hai.

### W011-3 · Nối vào workflow và chạy đủ ca

- **Nhánh:** `feat/TASK-011-w3-wire`. **Dùng repo thử.**
- **Được sửa:** `.github/workflows/agent.yml`, `README.md` (bảng kiểm chứng GĐ4)

| Ca | Kết quả đúng |
|---|---|
| Issue S thật, Worker làm đúng | PR code, CI xanh, khoá đã nhả, Owner merge được |
| `main` đổi trong lúc chạy | `base_moved`, không có PR |
| Tắt AI sau khi model xong | `ai_disabled`, không có PR |
| Patch sửa `package.json` | `patch_forbidden` |
| Finalize bị huỷ sau khi PR mở, rồi chạy lại | Vẫn một PR |
| Sau merge | SPEC trên `main` là `done`; CI `main` xanh |

Sau đó review độc lập và bug hunt.

**Kiểm:** link cho cả sáu ca.

## Verification
- Tests: `tests/ai/{check_patch,publish}.bats`.
- Commands: `CLAUDE.md` §2.
- Manual: bảng sáu ca.

## Risk / rollback
- Risk: patch vượt kiểm soát được đưa vào PR.
- Mitigation: danh sách cấm, so sha256, CI và Owner review; App không có quyền Workflows.
- Rollback: tắt nhánh build; đóng PR; trả SHA platform về bản trước.

## Handoff
- Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
- Báo cáo W011-1 (2026-12-22, phiên Claude Code, Opus; Supervisor duyệt kế hoạch, chờ review):
  - Đã đổi: `scripts/ai/check_patch.sh`, `tests/ai/check_patch.bats`
  - Test đỏ trước khi sửa: 19 test tên bắt đầu bằng "build"; 49 test chế độ plan giữ nguyên và xanh. Test "chế độ build: chưa hỗ trợ" bị thay vì hành vi đó hết đúng
  - Đã chạy: 68/68 test; `bash scripts/check.sh` và ShellCheck 0.11.0 (kết quả trong tin báo Supervisor)
  - Kiểm thực tế: ba patch code của W014-3 (issue 901, 902, 903, bỏ thay đổi `spec/`) đều qua
  - Cấm thêm so với gói: mọi thành phần đường dẫn bắt đầu bằng dấu chấm; `node_modules/`; `CLAUDE.local.md`, `AGENTS.override.md`; `npm-shrinkwrap.json`, lockfile của yarn, pnpm, bun, poetry, `pnpm-workspace.yaml`, `binding.gyp`, `uv.toml`, `requirements*.txt`, `setup.py`, `setup.cfg`; `vitest.workspace.*`, `vitest.setup.*`, `vite.config.*`, `postcss.config.*`, `prettier.config.*`, `jsconfig.json`, `pytest.ini`, `pytest.toml`, `tox.ini`, `ruff.toml`, `pyrightconfig.json`, `mypy.ini`; `sitecustomize.py`, `usercustomize.py`, `*.pth`
  - Diễn giải: `spec/`, `tests/acceptance/`, `ai/`, `scripts/ai/` chỉ cấm ở gốc repo, để `src/ai/` vẫn sửa được; tên file cấm ở mọi thư mục. Đổi tên tính là xoá cộng thêm: 2 file và toàn bộ số dòng
  - Còn hở: file mà cấu hình của từng repo trỏ tới với tên khác (ví dụ `setupFiles`), và script do `package.json` gọi (`tools/`, `scripts/`), không nhận ra được theo tên
  - Supervisor review (2026-12-22): đạt; thêm cấm `scripts/**` ở gốc, vì `package.json` có thể gọi script ở đó trong bước kiểm. File cấu hình mà từng repo tự trỏ tới (vd `setupFiles`) vẫn không nhận ra được theo tên; người review PR phải để ý.
- Báo cáo W011-2 (2026-12-22, phiên Claude Code, Opus; chờ Supervisor review):
  - Đã đổi: `scripts/ai/publish.sh`, `tests/ai/publish.bats`
  - Test đỏ trước khi sửa: 7 test chế độ build; 18 test cũ giữ nguyên và xanh
  - SPEC ở base không có hoặc không phải `approved`: thoát 13 `spec_invalid`, cùng mã với `prepare_build.sh`, chưa đẩy gì. Kiểm `git diff --cached` không đạt: thoát 1, vì `check_patch.sh` đáng ra đã chặn
  - Phép đổi status là cùng một đoạn awk với `verify.sh`; có test so hai đoạn, tự bỏ qua khi `verify.sh` chưa có trên nhánh. Khác một điểm: publish giữ nguyên file thiếu xuống dòng cuối, bản tạm của `verify.sh` thì thêm vào
  - `publish.sh build` không tự biết kết quả kiểm: workflow chỉ được gọi khi `verify.sh` thoát 0
- Sửa theo review độc lập (2026-12-22, cùng nhánh W011-2; chờ Supervisor review):
  - Bảng AC trong PR lấy bằng `read_acs` của `acceptance_report.py`; hàm này tách ra từ `read_spec`, cách chấm không đổi. AC quá 300 ký tự ghi "đã cắt, đọc SPEC"; quá 50 AC thì ghi số AC bị bỏ phía trên bảng
  - Ký tự điều khiển và `\|` trong AC phải đổi để không thoát khỏi code span; ô đó ghi "đã đổi ký tự, đọc SPEC". Backtick được giữ nguyên
  - Bảng lập trước khi đẩy nhánh; SPEC không phải UTF-8 thì thoát 13
  - `pr.sh` chỉ xoá dòng khớp trọn marker. Dòng nhắc tới marker được giữ, vì chỉ dòng cuối của thân PR được tin
  - `publish.sh` tắt `bash -x` để token không ra log
- Báo cáo W011-3, phần offline (2026-12-23, phiên Claude Code, Opus; chờ Supervisor review):
  - Đã đổi: `.github/workflows/agent.yml`, `scripts/ai/report.sh`, `tests/ai/{workflow,report_metrics}.bats`, ghi chú W012-1 trong TASK-012
  - `publish` làm thật cho cả `plan` và `build`, với artifact, sha256 và `meta.json` của vòng đạt. Bước "Tạo PR" chỉ xanh khi có số PR; job này không xanh thì `finalize` không gắn `ai:done`
  - `report.sh`: "xanh vòng đầu" là lần build đầu tiên thành công với `rounds` 1. Build thành công mà `rounds` là 0, null hoặc sai kiểu thì ghi thiếu dữ liệu
  - Test đỏ trước khi sửa: 5 test ở `workflow.bats`, 2 test ở `report_metrics.bats`. Test "build chưa tạo PR" bị thay vì hành vi đó hết đúng; dữ liệu mẫu của `report_metrics.bats` nay ghi `rounds` thật thay vì luôn 0
  - Đã chạy: Bats 490 test trên macOS (một ca bỏ qua vì chỉ dành cho Linux), 12/12 đột biến bị bắt, `scripts/check.sh`, ShellCheck 0.11.0, actionlint, zizmor. Hai test nối cả run (đạt vòng một, đạt vòng hai) dùng script thật và remote git tạm; `claude`, `gh` và `verify.sh` là giả
  - Chưa chạy: workflow trên GitHub, model thật, sáu ca của gói; `README.md` (bảng kiểm chứng GĐ4) chưa điền vì cần link các ca đó
  - Diễn giải: lần build đầu thất bại luôn tính là không xanh, kể cả khi chưa gọi model
- Bug hunt thủ công W011-3 (2026-12-23, phiên Claude Code, Opus; chính người viết tự săn nên không tính là độc lập):
  - Chưa chạy skill `bug-hunter`. Supervisor chấp nhận theo uỷ quyền chung của Owner ngày 2026-12-23; Owner chưa xác nhận riêng việc này
  - Phạm vi: `report.sh`. Phần `publish`, `publish.sh`, `pr.sh` giao phiên khác săn
  - Đã xác nhận: 1, đã sửa. `finalize` chết ở attempt 1 rồi được chạy lại lẻ thì sổ cái chỉ có dòng attempt 2 với 0 token; báo cáo coi là đủ số liệu. Nay ghi thiếu một dòng
  - Còn hở: attempt chạy lại mà thất bại thì không phân biệt được 0 token thật với dòng attempt trước bị mất. Chạy `reconcile.sh` trước khi lập báo cáo
- Bug hunt thủ công W011-3, phần `publish` trong `agent.yml`, `publish.sh`, `pr.sh`, `reconcile.sh` (2026-12-23, tại `f6a83a4`, phiên khác làm; người săn đã viết `check_patch.sh` và review `publish.sh` ở TASK-009). Chưa chạy skill `bug-hunter`; Supervisor chấp nhận theo uỷ quyền chung của Owner ngày 2026-12-23, Owner chưa xác nhận riêng:
  - Đã xác nhận: thân PR ghi "Các AC đạt trong job agent", đúng ra là job `verify`; đã sửa. Lỗi giả kết quả `verify` (TASK-010, sửa ở nhánh riêng) cũng làm hở vế đầu của AC1
  - Kiểm offline: SHA lệch, AI tắt, `main` đổi và 9 kiểu patch cấm đều không có nhánh, không có PR; SPEC khớp từng byte trừ giá trị `status` với 6 kiểu `.gitattributes`
  - Bị bác bỏ: thân PR quá dài; `reconcile.sh` làm ghi trùng khi danh sách run lặp giữa hai trang
  - Chưa kiểm: GitHub thật, sáu ca của gói này
- Báo cáo siết `check_patch.sh` (2026-12-23, nhánh `fix/TASK-011-patch-content`, phiên Claude Code, Opus; chờ review):
  - Kết luận review trước khi sửa: AC1 chưa đạt, vì phát hiện 1 cho patch quá cỡ lọt qua; AC2, phần `check_patch.sh`, đạt trong Bats; AC4 chưa đạt
  - Đã đổi: `scripts/ai/check_patch.sh`, `tests/ai/{check_patch,publish}.bats`, ADR-008, CONTRACTS §2 và §6
  - Năm phát hiện đã sửa, tất cả thoát 7:
    1. CR không đi cùng LF, U+2028, U+2029 giấu được số dòng thật, nên lách giới hạn 150 dòng. Thêm trần 64 KiB cho file patch ở cả hai chế độ
    2. Byte NUL sau 8000 byte đầu (git không thấy); file không phải UTF-8
    3. Đường dẫn mới trùng đường dẫn khác khi bỏ qua hoa thường hoặc dạng Unicode; ký tự gập thành ASCII (U+212A, U+017F, ß)
    4. Ký tự không hiển thị trong nội dung và đường dẫn mới. ZWJ chỉ được nằm giữa hai emoji, BOM chỉ ở đầu file
    5. Tên test do AI viết ở chế độ plan (xem CONTRACTS §2)
  - Khác kế hoạch đã duyệt: phát hiện 4 chặn rộng hơn, theo thuộc tính `Default_Ignorable_Code_Point` của Unicode cộng U+FFF0-FFFB. Bug hunt thấy danh sách ban đầu để lọt U+3164 (tên biến JavaScript hợp lệ mà không nhìn thấy), U+FE00-FE0D, U+00AD và vài ký tự khác
  - Test cũ phải đổi:
    - `check_patch.bats`, tên test tiếng Việt có dấu cách: chuyển sang chế độ build, vì plan nay cấm
    - `publish.bats`, ký tự điều khiển trong AC: mẫu có U+202E là ký tự đảo chiều bị cấm thật, thay bằng U+0085
    - `publish.bats`, SPEC không phải UTF-8: `check_patch.sh` nay chặn trước bằng mã 7; test dùng `check_patch` giả để vẫn kiểm mã 13 của `publish.sh`
  - Test đỏ trước khi sửa: 14 trong 16 test đầu, cộng test "ký tự không hiển thị trong code". Hai test còn lại kiểm nội dung hợp lệ vẫn được nhận. Test "đường dẫn mới không phải UTF-8" thêm sau, vì thử đột biến thấy còn thiếu
  - Đã chạy trên macOS: mọi file Bats, 561 đạt, 4 trong đó bỏ qua vì chỉ dành cho Linux; `check_patch.bats` 89/89; `check-progress.sh`; `git diff --check`. Sau đó chạy `scripts/check.sh` nguyên bản trên `c9afd4f`: thoát 0, mọi nhóm Bats, progress và whitespace PASS
  - Thử đột biến: 37/38 bị bắt. Con còn lại bỏ chốt kiểm số trường của `git diff --raw`; chốt này phòng output git hỏng, không dựng được bằng patch
  - Patch thật của issue 901, 902, 903: đạt ở cả chế độ build và plan
  - NOT-RUN: Linux (Docker không chạy, chờ CI); ShellCheck, actionlint, zizmor (máy chưa cài, `check.sh` báo SKIP)
  - Giới hạn: một dòng dài vẫn tính là 1 dòng, tới trần 64 KiB, nên người duyệt PR phải để ý; U+FE0E và U+FE0F được phép ở mọi chỗ (đã siết ở mục dưới); các ký tự điều khiển khác (vd ESC, U+0085) không bị chặn
  - Người viết bản sửa cũng là người săn lỗi, nên lượt này không tính là độc lập
- Sửa sau review `c9afd4f` (2026-12-23, nhánh `fix/TASK-011-patch-content`, phiên Claude Code khác phiên viết; chờ Supervisor review):
  - Lỗi: `ok` và `ok` + U+FE0F là hai biến khác nhau trong JavaScript và Python mà người duyệt không thấy; chuỗi 3000 ký tự loại này cũng lọt. Nay U+FE0E, U+FE0F chỉ được đứng ngay sau emoji (nhóm So, hoặc U+203C, U+2049, U+2194, U+3030, U+25FB đến U+25FE), hoặc trong phím số (`0-9 # *` + ký tự đó + U+20E3)
  - Test đỏ trước khi sửa: "U+FE0E, U+FE0F ngoài emoji: từ chối". Đối chứng xanh cả trước và sau. 5 đột biến ở phần mới đều bị bắt
  - `publish.bats`: trả lại mẫu U+202E cũ, dùng `check_patch` giả, để vẫn kiểm nhóm Cf ở `publish.sh`
  - Giới hạn, không sửa: script đọc cả file sau patch, nên file có sẵn U+200B, CR lẻ hoặc không phải UTF-8 thì AI không sửa được, kể cả ở dòng khác
  - Giới hạn, không sửa: chặn nhầm cờ England, Scotland, Wales (ký tự tag), U+200C trong tiếng Ba Tư. Emoji chữ i thông tin (U+2139 + U+FE0F) cũng bị chặn với mã 7, kể cả trong tài liệu, vì U+2139 dùng được trong tên biến; có test chốt
  - Giới hạn, không sửa: chữ dễ nhầm như `а` Cyrillic trong tên biến và tên file vẫn lọt; người duyệt PR phải để ý
  - Bug hunt (bug-hunter v3.2.1, chỉ quét, tuần tự, không tra tài liệu qua mạng; `check_patch.sh`): 1 phát hiện được xác nhận, mức thấp: vài ký tự chữ cổ khó thấy dùng được trong tên biến. Đã sửa, test đỏ trước: thêm U+13430 đến U+13455 (điều khiển và khoảng trống Ai Cập) và U+16FE4 (Khiết Đan) vào danh sách chặn
  - Giới hạn, không sửa: dấu nối chữ cổ U+2D7F, U+1107F, U+113D0, U+11A47, U+11A99, U+11F42, U+1BC9D vẫn dùng được trong tên biến. Chưa kiểm GitHub hiển thị chúng ra sao
  - Đồng bộ `testing`: mẫu tiêu đề chỉ có U+200B ở `publish.bats` nay bị `check_patch.sh` chặn trước bằng mã 7. Riêng mẫu này dùng `check_patch` giả để vẫn kiểm `publish.sh`; các mẫu khác giữ bản thật
  - Đã chạy trên WSL2, sau khi đồng bộ: `check_patch.bats` 92/92, `publish.bats` 41/41, 0 bỏ qua; `thu_check_patch.py`: ba ca giấu tên biến và chuỗi dài nay mã 7, các ca khác không đổi
  - Model viết phần sửa này và model review đều là `claude-opus-5-6`, trái DELIVERY_PLAN §5; đang chờ Owner quyết
- Review `publish.sh` cho AC1, AC2, AC4 và TASK-009 AC5 (2026-12-23, phiên Claude Code, Opus, tại `df91ab1`). Chưa tick AC nào
  - **Không hoàn toàn độc lập:** người review đã viết `check_patch.sh`, `verify.sh`, phần `pr.sh` ở #49 và vài dòng trong `publish.sh` (`3b74684`); đã review `publish.sh` ở TASK-009 và làm bug hunt ở mục trên. AC4 còn chờ một phiên chưa đọc `publish.sh` và `pr.sh`
  - AC1, AC2: đạt offline. AI tắt, SHA patch lệch, base lệch đều không có nhánh, không có PR, ở cả hai chế độ. SPEC so từng byte chỉ khác giá trị `status`; SPEC dùng CRLF, có byte NUL hoặc còn `draft` thì dừng. Còn chờ ca D4 đến D8 trên GitHub
  - Đã thử, không lỗi: 20.000 chuỗi ngẫu nhiên qua bộ render cmark-gfm không thoát khỏi code span của bảng; thông báo của remote và tên file lạ không thành lệnh Actions
  - Vừa, sửa ở mục dưới: bảng AC trong PR bỏ phần AC viết ở dòng tiếp theo mà không cảnh báo
  - Thấp: tạo PR lỗi thì nhánh `ai/*` ở lại. Cách dọn ở [RUNBOOK §4](../RUNBOOK.md#4-dọn-nhánh-ai-thừa)
  - Giới hạn, không sửa: số AC không bị giới hạn độ dài, nên nhiều AC có số rất dài làm thân PR vượt cỡ GitHub nhận và tạo PR lỗi. `AI_ENABLED` chỉ được đọc một lần khi `publish.sh` bắt đầu
- Sửa bảng AC (2026-12-23, nhánh `fix/TASK-011-ac-table-note`, cùng phiên, chờ phiên khác rà):
  - Đã đổi: `publish.sh`, `publish.bats`. Phía trên bảng ghi số dòng không trống trong mục Acceptance criteria mà không nằm trong bảng, và vị trí của tối đa 20 dòng. Không in nội dung các dòng đó
  - Bộ chấm không đổi, nên SPEC đang có không bị từ chối. `publish.sh` dùng thêm `ac_section` và `AC_LINE` của `acceptance_report.py`; đổi tên hai thứ này thì `publish.bats` đỏ
  - Test đỏ trước khi sửa: 3 test. Chưa chạy trên GitHub
  - Sửa sau review của phiên khác: tiêu đề `## ` rỗng, hoặc chỉ có chú thích hay thẻ HTML, làm bộ chấm coi mục Acceptance criteria đã hết trong khi người đọc không thấy chỗ ngắt. Nay phía trên bảng ghi số dòng của tiêu đề đó. Tiêu đề dài quá 1000 ký tự cũng được báo, để khỏi chạy regex chậm trên dữ liệu không tin cậy. Bộ chấm không đổi. Test đỏ trước khi sửa: 1; 6 đột biến đều bị bắt
  - Giới hạn, không sửa: `## x` nằm trong code fence hoặc trong chú thích HTML nhiều dòng cũng ngắt mục sớm. Dòng mở fence hay chú thích vẫn được đếm nên cảnh báo vẫn có, nhưng số dòng thiếu
- Báo cáo chặn `tools/` ở chế độ build (2026-12-23, phiên Claude Code, Opus; Supervisor duyệt kế hoạch, chờ tác giả `check_patch.sh` review):
  - Đã đổi: `scripts/ai/check_patch.sh`, `tests/ai/check_patch.bats`, `bootstrap/product/AGENTS.md`, `ai/prompts/worker.md`
  - Tái hiện trước khi sửa, với `check_patch.sh` và `verify.sh` thật trên bản sao tạm: code sai vẫn được `verify` cho đạt khi patch sửa file `setupFiles` tên lạ, plugin pytest tên lạ, hoặc script lint trong `tools/`. Không có phần gian thì cùng code đó bị `fail_code`. Repo thử hiện không có cấu hình kiểu này
  - Nay cấm `tools/**` ở gốc, giống `scripts/**`. File cấu hình trỏ tới bằng tên lạ thì chỉ có quy ước trong `AGENTS.md`: đặt trong `scripts/`, `tools/`, hoặc dùng tên đã cấm sẵn. Script không kiểm quy ước này
  - **Còn hở, đã tái hiện:** code sản phẩm import `vitest` rồi ghi đè `toBe` thì `verify` vẫn đạt, không cần sửa file cấu hình nào, vì code đó chạy cùng tiến trình với test. Chặn theo đường dẫn không kín được; **người duyệt PR phải đọc diff**
  - Đánh đổi: AI không làm được việc hợp lệ trong `tools/`. Ở repo thử, Owner phải tự sửa `tools/docs-builder`
  - Test đỏ trước khi sửa: 3 test
