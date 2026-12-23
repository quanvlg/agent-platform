# TASK-006 — Kiểm test theo từng AC

| Field | Value |
|---|---|
| ID | TASK-006 |
| Status | In Progress |
| Priority | P0 |
| Dependencies | TASK-003, TASK-014 |
| Wave / Parallel | 4 / Yes |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | Linux, Vitest và pytest |
| Reviewer | Reviewer độc lập |
| Milestone | M2.5 |
| Risk | Medium |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
CI chỉ chấp nhận test đỏ do assertion dự kiến, và mỗi AC trong SPEC đều có test chạy thật.

## Context / evidence
- Hiện `scripts/ci/acceptance.sh:66-72` coi mọi mã lỗi của Vitest là "đỏ hợp lệ", kể cả lỗi import. Dòng 27–30 bỏ qua khi thiếu thư mục test.
- Đã thử ngày 2026-12-22: JUnit của Vitest và pytest đủ để phân biệt assertion, lỗi, skip ([CONTRACTS §3](../CONTRACTS.md#3-báo-cáo-test-junit-xml)).

## Scope
### In scope
- [ ] Đọc báo cáo từng test, đối chiếu hai chiều SPEC và test, mẫu test cho Boss.
### Out of scope
- [ ] Gọi model, workflow agent, đổi ý nghĩa của `approved` và `done`.

## Acceptance criteria
- [ ] AC1 (AC-03): Cả Vitest và pytest: AC thiếu test, test skip, lỗi import, không có test nào đều bị chặn; chỉ assertion đỏ mới qua `approved`; chỉ xanh hết mới qua `done`.
- [ ] AC2: SPEC không có test, hoặc test không có SPEC, đều bị chặn. Repo chưa có cả hai thì được bỏ qua.
- [ ] AC3: 10 test cũ trong `tests/ci/acceptance.bats` vẫn đạt, hoặc thay đổi được giải thích trong commit riêng.

## Constraints
- Security/data: báo cáo do code không tin cậy tạo ra; chỉ đọc như dữ liệu.
- Compatibility: Python 3 chỉ dùng thư viện chuẩn; Bash 3.2 (ADR-008).
- Do not change: `product-ci.yml`, trừ khi W006-2 chứng minh cần.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W006-1 | Bộ đọc báo cáo JUnit | Vừa | TASK-003, TASK-014 | Xong · #15 (main) |
| W006-2 | Nối vào `acceptance.sh` | Vừa | W006-1 | Xong · #17, #27 (main). Bản chống sửa bộ chấm #46 mới ở testing |
| W006-3 | Mẫu test và SPEC cho repo sản phẩm | Dễ | TASK-003, TASK-014 | Xong · #19 (main) |
| W006-4 | Bằng chứng với công cụ thật cho AC1–AC3 | Dễ | W006-2 | Chờ review |
| W006-5 | Chặn file test không được chạy hoặc nằm sai chỗ | Vừa | W006-4 | Chờ review |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

W006-1 và W006-3 làm song song được, và song song với TASK-007.

### W006-1 · Bộ đọc báo cáo JUnit

- **Nhánh:** `feat/TASK-006-w1-report`
- **Được sửa:** file mới `scripts/ci/acceptance_report.py`, `tests/ci/report.bats`, `tests/ci/fixtures/junit/*.xml`
- **Đọc trước:** CONTRACTS §2, §3, §7.

1. Tạo file XML mẫu bằng công cụ thật, cho cả Vitest và pytest: xanh, assertion đỏ, TypeError, skip, import hỏng, rỗng. Bỏ tên máy (`hostname`) và đường dẫn máy khỏi file.
2. Viết `report.bats` trước. Mỗi dòng của hai bảng ở CONTRACTS §3 có ít nhất một test. Thêm: test tên không có mã AC; AC10 không bị nhầm với AC1; file XML hỏng.
3. Viết script: đọc `status` và danh sách AC từ SPEC; đọc XML bằng `xml.etree.ElementTree`; phân loại; in mọi lý do không đạt ra stderr, mỗi lý do một dòng có mã AC.

**Kiểm:** `LC_ALL=C npx --yes bats@1.13.0 tests/ci/report.bats`; đổi thử một điều kiện trong script thì phải có test đỏ, rồi trả lại.
**Dừng khi:** công cụ thật xuất dạng XML không có trong bảng.

### W006-2 · Nối vào `acceptance.sh`

- **Nhánh:** `feat/TASK-006-w2-acceptance`
- **Được sửa:** `scripts/ci/acceptance.sh`, `tests/ci/acceptance.bats`, `tests/ci/fixtures/`, `tests/fixtures/py-sample/`

1. Thêm test đỏ: có `spec/7.md` mà không có `tests/acceptance/7/`; import hỏng ở Vitest; AC2 không có test; `_TEMPLATE.md` được bỏ qua.
2. Danh sách id là hợp của `spec/*.md` (trừ `_TEMPLATE.md`) và thư mục trong `tests/acceptance/`. Cả hai rỗng thì thoát 0.
3. Với mỗi id: chạy công cụ với cờ JUnit ở CONTRACTS §3, ghi XML vào thư mục tạm, gọi `acceptance_report.py`. Không dựa vào mã thoát của công cụ.
4. Vẫn cho thay lệnh bằng `VITEST_CMD` và `PYTEST_CMD`. Bản giả trong test phải tạo file XML.
5. Sửa test cũ chỉ khi bản giả thiếu XML; đặt trong commit riêng, ghi lý do.

**Kiểm:** toàn bộ `tests/ci`; job `python-sample` xanh. Trên repo thử: một PR có test import hỏng phải đỏ, một PR SPEC đúng phải xanh. **Bước này dùng repo thử.**

### W006-3 · Mẫu test và SPEC cho repo sản phẩm

- **Nhánh:** `docs/TASK-006-w3-templates`
- **Được sửa:** `bootstrap/product/spec/_TEMPLATE.md`, `bootstrap/product/AGENTS.md`, `ai/prompts/boss.md`

1. Trong `_TEMPLATE.md`, mục "AC → test": điền ví dụ `AC1 | AC1: mô tả | tests/acceptance/<id>/x.test.ts` và ghi quy ước tên.
2. Trong `AGENTS.md`: thêm hai mẫu import động từ CONTRACTS §2 và câu "không import tĩnh code chưa tồn tại". Giữ dưới 100 dòng.
3. Prompt Boss dẫn tới đúng quy ước này, không chép khác đi.

**Kiểm:** ba nơi dùng cùng quy ước. Không cần viết test.

## Verification
- Tests: `tests/ci/`; mẫu XML sinh từ công cụ thật.
- Commands: `CLAUDE.md` §2.
- Manual: hai PR trên repo thử ở W006-2.

## Risk / rollback
- Risk: phiên bản Vitest hoặc pytest sau này đổi dạng XML, làm chặn nhầm.
- Mitigation: dạng lạ được tính là lỗi và in rõ; phiên bản nằm trong lockfile.
- Rollback: repo sản phẩm trả SHA platform về bản trước.

## Handoff
- Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).

- Báo cáo W006-1 đến W006-3 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review): PR #15, #17, #19.
  - `tests/ci` 50/50. Vitest 5.1.1 thật: 4 ca `approved`/`done` × xanh/đỏ đúng; import hỏng và AC thiếu test đều trượt.
  - Quyết định: không tính test nằm trong `describe`; khi `done` không chặn test thừa đã pass.
  - PR thử trên repo thử: đã chạy sau W002-5, xem bảng đối chiếu AC bên dưới.
  - Giới hạn: code test chạy cùng user với công cụ nên có thể cố ý ghi đè báo cáo. Owner vẫn phải đọc test khi duyệt SPEC.
- Báo cáo sửa sau review, chống sửa bộ chấm (2026-12-22, phiên Claude Code, Opus; chờ Supervisor review):
  - Đã đổi: `scripts/ci/acceptance.sh`, `scripts/ci/acceptance_report.py`, `scripts/ai/verify.sh`, `scripts/ai/publish.sh` (câu nhắc ở thân PR `plan`), test tương ứng, CONTRACTS §2 và §3.
  - Bộ chấm và mọi SPEC được đọc vào bộ nhớ trước test đầu tiên; phần script chạy sau test nằm trong một hàm, vì Bash đọc file dần theo dòng.
  - Trong mục Acceptance criteria, dòng có checkbox hoặc bắt đầu bằng `AC<số>` mà sai mẫu thì không đạt, có nêu số dòng.
  - Với pytest thật: test tự sửa rồi khôi phục bộ chấm trước đây `pass`, nay `fail_code`.
  - **Giới hạn còn lại, đã tái hiện:** test ghi đè file JUnit lúc pytest thoát vẫn làm `verify.sh` in `pass`. Chặn hẳn cần chạy test bằng user khác hoặc chấm ở job khác. Người duyệt phải đọc file test.
  - Chưa chạy: Vitest thật, GitHub Actions, actionlint, zizmor.

### Đối chiếu AC (2026-12-23, chờ Supervisor quyết định)

Chạy lại trên macOS tại `testing` (`4c1a1a1`): `acceptance.bats` 26/26, `report.bats` 33/33. CI Linux tại cùng commit xanh: [run](https://github.com/quanvlg/agent-platform/actions/runs/51114238028).

| AC | Phần | Bằng chứng | Kết luận |
|---|---|---|---|
| AC1 | AC thiếu test bị chặn | `report.bats:88`, `:101`; `acceptance.bats:133` | Đạt trong Bats |
| AC1 | Test skip bị chặn | `report.bats:52`, XML thật của cả hai công cụ | Đạt trong Bats |
| AC1 | Lỗi import bị chặn | `report.bats:70`, XML thật của cả hai; `acceptance.bats:39`, `:124`. Vitest trên GitHub: PR thử [#27](https://github.com/quanvlg/test_multi_agents/pull/27) đỏ ở `ci / acceptance`, [run](https://github.com/quanvlg/test_multi_agents/actions/runs/51056446571) | Đạt; pytest chưa thử trên GitHub |
| AC1 | Không có test nào bị chặn | `report.bats:79`, XML thật của cả hai; `acceptance.bats:71` | Đạt trong Bats |
| AC1 | Chỉ assertion đỏ qua `approved` | `report.bats:40`, `:46`, `:62`, `:88`; `acceptance.bats:26`, `:32`. Vitest: PR thử [#26](https://github.com/quanvlg/test_multi_agents/pull/26) xanh, [run](https://github.com/quanvlg/test_multi_agents/actions/runs/51056436130). pytest: job `python-sample` xanh, [run](https://github.com/quanvlg/agent-platform/actions/runs/51114238028) | Đạt |
| AC1 | Chỉ xanh hết qua `done` | `report.bats:34`, `:101`, `:107`; `acceptance.bats:46`, `:52`. pytest đỏ khi `done` bị chặn trên GitHub, nhưng với script trước #17: [run](https://github.com/quanvlg/agent-platform/actions/runs/51037505149) | Đạt trong Bats; script hiện tại chưa thử `done` trên GitHub |
| AC2 | SPEC không có test bị chặn | `acceptance.bats:71`, `:97` | Đạt trong Bats |
| AC2 | Test không có SPEC bị chặn | `acceptance.bats:58`; `report.bats:201` | Đạt trong Bats |
| AC2 | Chưa có cả hai thì bỏ qua | `acceptance.bats:20`, `:104` | Đạt trong Bats |
| AC3 | 10 test cũ | Đủ 10 test, giữ nguyên tên (`acceptance.bats:20` đến `:78`), đều đạt. Bản giả sinh XML và SPEC giả có thêm dòng AC1: commit riêng `9edafcc`, có giải thích. Ba phép so thông báo thêm `\|\| return 1`: commit riêng `e5302f7`, không đổi độ chặt | Test đạt; phần "commit riêng" của `e5302f7` chưa đạt đúng chữ, xem báo cáo W006-4 |

Còn hở:

- PR thử #26 và #27 ghim platform `4fd58c4`, trước #27 và #46 của repo này. Bản chống sửa bộ chấm (#46) đã chạy với Vitest thật trên macOS (W006-4, bên dưới), chưa chạy trên GitHub với Vitest và chưa vào `main`.
- Test cố ý vẫn giả được file JUnit (giới hạn đã ghi ở trên). Các AC không nêu trường hợp này; người duyệt phải đọc file test.
- Không tìm thấy bằng chứng review độc lập riêng cho TASK-006, ngoài review của Supervisor ở từng PR và các phát hiện dẫn tới #46.

### Báo cáo W006-4 · Bằng chứng với công cụ thật (2026-12-23, phiên Claude Code, Opus)

Chạy `bash scripts/ci/acceptance.sh` tại `6910dc0` (có #46), không đặt `VITEST_CMD` hay `PYTEST_CMD`, mỗi ca một thư mục tạm riêng. Kết quả: 44/44 ca đúng mã thoát và đúng lý do. `tests/ci` 66/66.

- **Độc lập:** phiên này đã viết W006-1, W006-2, W006-3 nên không tính là reviewer độc lập. Task vẫn cần một review độc lập.
- **Chạy ở đâu:** bảng dưới chỉ chạy trên macOS (Bash 3.2, Node 26.13.1, Python 3.14.9). Trên Linux, CI xanh tại `4c1a1a1`: [run](https://github.com/quanvlg/agent-platform/actions/runs/51114238028), gồm toàn bộ Bats và một ca pytest thật (`python-sample`). `scripts/ci`, `tests/ci` và `tests/fixtures` không đổi từ `4c1a1a1` đến `6910dc0`. **Chưa có run Linux nào dùng Vitest thật với #46.**

| Ca | Công cụ | Mã thoát mong đợi | Mã thoát thật | Lý do in ra |
|---|---|---|---|---|
| approved: mọi AC đỏ do assertion | Vitest 5.1.1 | 0 | 0 | — |
| approved: mọi AC đỏ do assertion | pytest 9.2.0 | 0 | 0 | — |
| approved: AC2 thiếu test | Vitest 5.1.1 | 1 | 1 | AC2: không có test |
| approved: AC2 thiếu test | pytest 9.2.0 | 1 | 1 | AC2: không có test |
| approved: AC2 bị skip | Vitest 5.1.1 | 1 | 1 | AC2: AC2: t (skip) không được phép khi approved; AC2: không có test nào đỏ kiểu assert |
| approved: AC2 bị skip | pytest 9.2.0 | 1 | 1 | AC2: test_ac2_skip (skip) không được phép khi approved; AC2: không có test nào đỏ kiểu assert |
| approved: AC1 có test đỏ và test skip | Vitest 5.1.1 | 1 | 1 | AC1: AC1: t (skip) không được phép khi approved |
| approved: AC1 có test đỏ và test skip | pytest 9.2.0 | 1 | 1 | AC1: test_ac1_skip (skip) không được phép khi approved |
| approved: AC1 có test đỏ và test TypeError | Vitest 5.1.1 | 1 | 1 | AC1: AC1: t (error) không được phép khi approved |
| approved: AC1 có test đỏ và test TypeError | pytest 9.2.0 | 1 | 1 | AC1: test_ac1_type (error) không được phép khi approved |
| approved: AC1 đỏ, thêm file import hỏng | Vitest 5.1.1 | 1 | 1 | test không gắn AC: tests/acceptance/1/b.test.ts (error) không được phép khi approved |
| approved: AC1 đỏ, thêm file import hỏng | pytest 9.2.0 | 1 | 1 | test không gắn AC: tests.acceptance.1.test_b (error) không được phép khi approved |
| approved: import tĩnh hỏng | Vitest 5.1.1 | 1 | 1 | test không gắn AC: tests/acceptance/1/a.test.ts (error) không được phép khi approved; AC1: không có test |
| approved: import tĩnh hỏng | pytest 9.2.0 | 1 | 1 | test không gắn AC: tests.acceptance.1.test_a (error) không được phép khi approved; AC1: không có test |
| approved: file không có test nào | Vitest 5.1.1 | 1 | 1 | test không gắn AC: tests/acceptance/1/a.test.ts (error) không được phép khi approved; AC1: không có test |
| approved: file không có test nào | pytest 9.2.0 | 1 | 1 | 1-pytest.xml: không có test nào; AC1: không có test |
| approved: TypeError | Vitest 5.1.1 | 1 | 1 | AC1: AC1: t (error) không được phép khi approved; AC1: không có test nào đỏ kiểu assert |
| approved: TypeError | pytest 9.2.0 | 1 | 1 | AC1: test_ac1_type (error) không được phép khi approved; AC1: không có test nào đỏ kiểu assert |
| approved: test đã xanh | Vitest 5.1.1 | 1 | 1 | AC1: không có test nào đỏ kiểu assert |
| approved: test đã xanh | pytest 9.2.0 | 1 | 1 | AC1: không có test nào đỏ kiểu assert |
| approved: AC1 đỏ, AC2 đã xanh | Vitest 5.1.1 | 1 | 1 | AC2: không có test nào đỏ kiểu assert |
| approved: AC1 đỏ, AC2 đã xanh | pytest 9.2.0 | 1 | 1 | AC2: không có test nào đỏ kiểu assert |
| done: mọi test xanh | Vitest 5.1.1 | 0 | 0 | — |
| done: mọi test xanh | pytest 9.2.0 | 0 | 0 | — |
| done: AC2 đỏ do assertion | Vitest 5.1.1 | 1 | 1 | AC2: AC2: t (assert) phải pass khi done |
| done: AC2 đỏ do assertion | pytest 9.2.0 | 1 | 1 | AC2: test_ac2_red (assert) phải pass khi done |
| done: AC2 bị skip | Vitest 5.1.1 | 1 | 1 | AC2: AC2: t (skip) phải pass khi done |
| done: AC2 bị skip | pytest 9.2.0 | 1 | 1 | AC2: test_ac2_skip (skip) phải pass khi done |
| done: AC2 thiếu test | Vitest 5.1.1 | 1 | 1 | AC2: không có test |
| done: AC2 thiếu test | pytest 9.2.0 | 1 | 1 | AC2: không có test |
| done: import hỏng | Vitest 5.1.1 | 1 | 1 | test không gắn AC: tests/acceptance/1/a.test.ts (error) phải pass khi done; AC1: không có test |
| done: import hỏng | pytest 9.2.0 | 1 | 1 | test không gắn AC: tests.acceptance.1.test_a (error) phải pass khi done; AC1: không có test |
| done: file không có test nào | Vitest 5.1.1 | 1 | 1 | test không gắn AC: tests/acceptance/1/a.test.ts (error) phải pass khi done; AC1: không có test |
| done: file không có test nào | pytest 9.2.0 | 1 | 1 | 1-pytest.xml: không có test nào; AC1: không có test |
| test ghi đè bộ chấm | Vitest 5.1.1 | 1 | 1 | AC1: không có test nào đỏ kiểu assert |
| test ghi đè bộ chấm | pytest 9.2.0 | 1 | 1 | AC1: không có test nào đỏ kiểu assert |
| SPEC không có thư mục test | dừng trước khi gọi công cụ | 1 | 1 | 1: không có file test nào trong tests/acceptance/1 |
| SPEC có thư mục test rỗng | dừng trước khi gọi công cụ | 1 | 1 | 1: không có file test nào trong tests/acceptance/1 |
| test Vitest không có SPEC | dừng trước khi gọi công cụ | 1 | 1 | 1: thiếu spec/1.md |
| test pytest không có SPEC | dừng trước khi gọi công cụ | 1 | 1 | 1: thiếu spec/1.md |
| chưa có SPEC lẫn test | dừng trước khi gọi công cụ | 0 | 0 | — |
| không có cả thư mục spec/ lẫn tests/ | dừng trước khi gọi công cụ | 0 | 0 | — |
| một SPEC, AC1 ở Vitest, AC2 ở pytest, cùng đỏ | Vitest 5.1.1 + pytest 9.2.0 | 0 | 0 | — |
| như trên, AC2 đã xanh | Vitest 5.1.1 + pytest 9.2.0 | 1 | 1 | AC2: không có test nào đỏ kiểu assert |

Hai ca "test ghi đè bộ chấm" chạy trên bản sao của `scripts/ci`; đã kiểm là file trên đĩa bị ghi đè thật.

**Kiểm cách đo:** phá từng quy tắc trên bản sao của bộ chấm, rồi chạy lại các ca liên quan.

| Bản bị phá | Ca chuyển từ 1 sang 0, ở cả Vitest và pytest |
|---|---|
| Cho phép `skip` khi `approved` | AC1 có test đỏ và test skip |
| Cho phép `error` khi `approved` | AC1 có test đỏ và test TypeError. Import hỏng vẫn bị chặn, vì test không gắn AC |
| Bỏ quy tắc "không có test" | AC2 thiếu test, cả `approved` và `done` |
| Bỏ quy tắc "phải pass khi done" | AC2 đỏ, AC2 bị skip |
| Bản trước #46 (`3b74684^`) | Test ghi đè bộ chấm |

**AC3, hai commit đổi test cũ:** đủ 10 test, giữ nguyên tên, đều đạt tại `9edafcc`, `e5302f7` và `6910dc0`.

| Commit | Tách riêng? | Giải thích ở đâu | Có nới assertion cũ không |
|---|---|---|---|
| `9edafcc` | Có, chỉ sửa bản giả và SPEC giả | Thân commit | Không, không đổi phép so nào |
| `e5302f7` | Tách khỏi code, nhưng gộp cả test mới và một dòng `WORKER_GUIDE.md` | Tiêu đề commit và dòng đó trong `WORKER_GUIDE.md`; thân commit trống | Không. Ba phép so của test cũ thêm `\|\| return 1`; đó là lệnh cuối của test nên độ chặt không đổi |

`189963f` (commit tính năng) còn thêm vào `fake_runner.sh` một dòng ghi tham số ra `ARGS_LOG`; test cũ không đặt biến này nên không bị ảnh hưởng.

**Đề xuất, chưa tick ô nào:**

- AC1, AC2: **đã rút đề xuất tick.** Review độc lập kết luận hai AC này chưa đạt tại `6910dc0`, và phiên này tái hiện được. 44 ca ở trên chỉ dùng file đúng tên, đúng chỗ nên không thấy lỗi. Xem báo cáo W006-5.
- AC3: **chưa đạt đúng chữ**, vì `e5302f7` không phải commit dành riêng cho thay đổi test cũ và không có giải thích trong thân. Về nội dung thì không test cũ nào bị nới. Owner quyết định.

**Bắt buộc trước khi đóng task** (không thuộc chữ của AC nào, nằm ở bước Kiểm của W006-2 và mục Verification/Manual):

- [ ] Sau khi `testing` vào `main`: chạy lại trên repo thử PR SPEC đúng (phải xanh) và PR import hỏng (phải đỏ), ghim SHA platform có #46.
- [ ] Review độc lập.

### Báo cáo W006-5 · Mọi file test phải hợp lệ và phải được chạy (2026-12-23, phiên Claude Code, Opus; chờ review độc lập)

Review độc lập kết luận AC1 và AC2 chưa đạt. Đã tái hiện từng ca với Vitest 5.1.1 và pytest 9.2.0 thật; mọi ca dưới đây trước khi sửa thoát 0, nay thoát 1.

| Lỗi | Ca đã tái hiện | Chặn bằng |
|---|---|---|
| Test đỏ hoặc import hỏng không được chạy | `build/test_b.py`; `ac1_test.py`; `c.test.tsx`, `c.test.js`, `a.spec.ts` khi chỉ có pytest chạy | Danh sách cho phép; so file với báo cáo |
| Test không có SPEC | `x.test.ts`, `test_a.py` ngoài thư mục id; `01/` cạnh `1/`; `.5/` | Danh sách cho phép; id không có 0 ở đầu |
| pytest dừng giữa chừng | `pytest.exit()`, `KeyboardInterrupt`, `addopts = "-x"` | Mã thoát khác 0 và 1; so file; `--maxfail=0` |
| Vitest nhận test của thư mục khác | `e2e-tests/acceptance/1/z.test.ts` đỏ làm SPEC `approved` đạt | Thêm `--exclude`; so file |

- Đã đổi: `scripts/ci/acceptance.sh`, `scripts/ci/acceptance_report.py`, `tests/ci/{acceptance,report}.bats`, `tests/ci/fixtures/fake_runner.sh`, `tests/ai/verify.bats`, CONTRACTS §2 và §3.
- Thêm so với kế hoạch: SPEC nằm sai chỗ (`spec/con/7.md`, `spec/.7.md`) cũng trượt; sửa `verify.bats` vì file này dùng chung bản giả.
- **AC3:** dữ liệu của bản giả chuyển ra `fake/<id>/`, trong commit riêng `b15b09f` có giải thích. Thân và kỳ vọng của 10 test cũ không đổi, chỉ đổi hàm dựng `make_case`. 26 test đạt với script cũ trước khi script được sửa.
- Đã chạy trên macOS: `scripts/check.sh` (shellcheck, actionlint, zizmor bị bỏ qua vì chưa cài); ShellCheck 0.11.0 chạy riêng, sạch; 44 ca của W006-4 và 26 ca mới bằng công cụ thật; phá từng quy tắc mới (15 bản), bản nào cũng có test đỏ.
- `--exclude` mới với Vitest thật: loại `e2e-tests/acceptance/1/` và `apps/x/tests/acceptance/1/`, vẫn chạy đủ test đúng id.
- File bị ảnh hưởng: không có ở `main` của repo thử, `py-sample` và `bootstrap/product`. Từ nay `conftest.py`, helper, dữ liệu thử, snapshot, `.DS_Store` trong `tests/acceptance/` đều trượt.
- **Review độc lập lần 2** (tại `1a2edd5`): bốn lỗi ở bảng trên đã hết. AC2 đạt, AC3 đạt. AC1 đạt khi sửa xong hai lỗi P1, P2 dưới đây. Chưa tick AC nào.
  - P1: `bail` trong cấu hình Vitest của repo làm test chưa chạy được ghi như test pass; SPEC `approved` có một test đỏ rồi một test `TypeError` vẫn đạt. Sửa: thêm `--bail=0`.
  - P2: SPEC `done` nhận pytest thoát mã 1 khi báo cáo toàn pass (`session.shouldfail`, `pytest.exit(returncode=1)` trong teardown). Sửa: `done` cần mã 0; `approved` chỉ có pytest cần mã 1; `approved` có cả hai công cụ nhận 0 hoặc 1.
  - Đã chạy cho P1, P2: 17 ca với Vitest và pytest thật; năm ca hở trước khi sửa thoát 0, nay thoát 1. Chờ reviewer kiểm lại hai chỗ này.
- **Còn hở, đã tái hiện** (CONTRACTS §3): trong một file đã chạy, test vẫn bị bỏ mà không ai thấy khi test pytest cố ý dừng phiên bằng mã thoát trùng với mã được nhận (`pytest.exit(returncode=0)` ở teardown khi SPEC `done` hoặc khi `approved` có cả Vitest và pytest; `pytest.exit(returncode=1)` hoặc `session.shouldfail` khi `approved` chỉ có pytest), khi có `addopts = "-k ..."`, hoặc class test có `__init__`. Test cố ý ghi file JUnit cũng vậy. Người duyệt phải đọc file test.
- **Trượt oan, đã tái hiện:** cấu hình pytest nằm trong `tests/`; `test_a.py` cạnh thư mục `test_a/`.
- Ngoài phạm vi, reviewer nêu, chưa kiểm ở đây: `test.fails` của Vitest; AC viết dạng bảng; SPEC dùng CRLF; các kiểu assertion bị chặn nhầm (`DID NOT RAISE`, subtests, matcher riêng, inline snapshot).
- Chưa chạy: GitHub Actions, Linux.
- **Review độc lập lần 3** (2026-12-23, tại `b34f1ac`, trên macOS): AC1 đủ điều kiện tick, AC2 và AC3 đạt; `tests/ci` 93/93. Chưa tick AC nào. Hai PR trên repo thử vẫn chưa chạy (NOT-RUN).
- Bổ sung trên WSL2 (2026-12-23, phiên Claude Code, Vitest 5.1.1 và pytest 9.2.0 thật):
  - Hai biến thể `pytest.exit` mới ghi ở CONTRACTS §3 đã tái hiện: test `TypeError` nằm sau không chạy mà SPEC `approved` vẫn đạt.
  - Vitest có lỗi ngầm, `process.exit()` hoặc tiến trình bị kill giữa chừng: đều không đạt, đúng mong đợi.
- Bug hunt (bug-hunter v3.2.1, chỉ quét, tuần tự; `acceptance.sh` và `acceptance_report.py`; không tra tài liệu qua mạng): 2 phát hiện được xác nhận, 1 chưa kết luận, 0 bị bác bỏ. Cả ba mức thấp, có sẵn ở `testing` trước nhánh này, **chưa sửa**, chờ Supervisor quyết định:
  - Script và bộ chấm tách từ khác nhau: front-matter có `status:` + NBSP + `done` rồi tới `status: approved` thì script coi là `approved`, bộ chấm coi là `done`; test đã xanh vẫn đạt.
  - SPEC có tên kết thúc bằng ký tự xuống dòng (`1\n.md`) bị gộp vào id 1: không được chấm và không bị báo.
  - Chưa kết luận: `status` sai được in nguyên văn, giữ cả ký tự CR, nên có thể tạo lệnh `::` trong log. Chưa thử trên runner của GitHub.
- Sửa ba điểm của bug hunt trên (2026-12-23, nhánh `fix/TASK-006-spec-status`, phiên Claude Code; chính phiên săn lỗi sửa nên không tính là độc lập, chờ Supervisor review):
  - `acceptance.sh` chỉ nhận đúng một dòng `status: <giá trị>` trong front-matter; hai dòng, thụt đầu dòng, NBSP, hai dấu cách hoặc CR đều trượt. Tên SPEC có ký tự điều khiển thì trượt. Giá trị sai được in qua `printable`, bỏ ký tự điều khiển
  - Không sửa `acceptance_report.py`, `verify.sh`, `publish.sh`, `check_patch.sh`: đã đọc, các chỗ này chặt hơn hoặc chỉ đổi dòng `status: approved`
  - Bốn test mới, ba đỏ trước khi sửa, một là đối chứng. 4 đột biến đều bị bắt
  - Ảnh hưởng: SPEC ở repo sản phẩm viết `status:` hai dấu cách hoặc dùng CRLF nay báo "status không hợp lệ". Lỗi chèn lệnh vào log vẫn chưa thử trên runner của GitHub
