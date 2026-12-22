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
| W006-1 | Bộ đọc báo cáo JUnit | Vừa | TASK-003, TASK-014 | Xong |
| W006-2 | Nối vào `acceptance.sh` | Vừa | W006-1 | Xong |
| W006-3 | Mẫu test và SPEC cho repo sản phẩm | Dễ | TASK-003, TASK-014 | Xong |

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
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).

- Báo cáo W006-1 đến W006-3 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review): PR #15, #17, #19.
  - `tests/ci` 50/50. Vitest 5.1.1 thật: 4 ca `approved`/`done` × xanh/đỏ đúng; import hỏng và AC thiếu test đều trượt.
  - Quyết định: không tính test nằm trong `describe`; khi `done` không chặn test thừa đã pass.
  - Chưa chạy: PR thử trên repo thử (chờ W002-5).
  - Giới hạn: code test chạy cùng user với công cụ nên có thể cố ý ghi đè báo cáo. Owner vẫn phải đọc test khi duyệt SPEC.
- Báo cáo sửa sau review, chống sửa bộ chấm (2026-12-22, phiên Claude Code, Opus; chờ Supervisor review):
  - Đã đổi: `scripts/ci/acceptance.sh`, `scripts/ci/acceptance_report.py`, `scripts/ai/verify.sh`, `scripts/ai/publish.sh` (câu nhắc ở thân PR `plan`), test tương ứng, CONTRACTS §2 và §3.
  - Bộ chấm và mọi SPEC được đọc vào bộ nhớ trước test đầu tiên; phần script chạy sau test nằm trong một hàm, vì Bash đọc file dần theo dòng.
  - Trong mục Acceptance criteria, dòng có checkbox hoặc bắt đầu bằng `AC<số>` mà sai mẫu thì không đạt, có nêu số dòng.
  - Với pytest thật: test tự sửa rồi khôi phục bộ chấm trước đây `pass`, nay `fail_code`.
  - **Giới hạn còn lại, đã tái hiện:** test ghi đè file JUnit lúc pytest thoát vẫn làm `verify.sh` in `pass`. Chặn hẳn cần chạy test bằng user khác hoặc chấm ở job khác. Người duyệt phải đọc file test.
  - Chưa chạy: Vitest thật, GitHub Actions, actionlint, zizmor.
