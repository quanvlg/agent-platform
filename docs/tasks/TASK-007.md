# TASK-007 — Phục hồi run và PR

| Field | Value |
|---|---|
| ID | TASK-007 |
| Status | In Progress |
| Priority | P0 |
| Dependencies | TASK-003, TASK-014 |
| Wave / Parallel | 4 / Yes |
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
Sau sự cố hoặc khi chạy lại, không bao giờ có hai run cùng giữ khoá, không có hai PR cho một việc, và nhãn issue luôn đúng.

## Context / evidence
- `scripts/ai/janitor.sh:50-52` nhả khoá khi quá TTL dù run còn chạy. Thiết kế yêu cầu xác nhận run đã dừng.
- TTL 50 phút không đủ cho hai vòng: 5 + 2 × (15 + 10) + 5 + 5 = 65 phút.
- `gate.sh:72-73` và `finalize.sh:32-35` không gỡ nhãn kết quả cũ, nên issue có thể mang cả `ai:failed` và `ai:done`.

## Scope
### In scope
- [ ] Janitor, TTL, nhãn kết quả, tìm hoặc tạo PR không trùng.
### Out of scope
- [ ] Gọi model, tạo patch, kiểm patch.

## Acceptance criteria
- [ ] AC1 (AC-04): Run quá hạn còn chạy thì khoá giữ nguyên và janitor báo lỗi rõ; run đã dừng thì khoá được nhả, issue sang `ai:failed`.
- [ ] AC2 (AC-04): Chạy lại sau khi PR đã mở thì dùng lại PR đó, không tạo PR thứ hai.
- [ ] AC3: Mỗi issue chỉ có một nhãn trạng thái `ai:*` tại một thời điểm; TTL đủ cho hai vòng và có test giữ điều đó.
- [ ] AC4: Review độc lập và bug hunt xong, kết quả ghi trong Handoff.

## Constraints
- Security/data: không thêm quyền cho App. Janitor không tự huỷ run vì cần quyền Actions ghi.
- Compatibility: Bash 3.2 và 5.
- Do not change: cách `lock.sh` tạo và so khoá.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W007-1 | Janitor không nhả khoá của run còn chạy | Vừa | TASK-003, TASK-014 | Xong · #16 (main). Thử trên GitHub ở W007-5 |
| W007-2 | TTL cho hai vòng | Dễ | W007-1 | Xong · #18 (main) |
| W007-3 | Một nhãn trạng thái duy nhất | Dễ | TASK-003, TASK-014 | Xong · #20 (main). Thử trên GitHub ở W007-5 |
| W007-4 | `pr.sh`: tìm hoặc tạo PR | Vừa | TASK-003, TASK-014 | Xong · #21 (main). Thử trên GitHub ở W007-5 |
| W007-5 | Kiểm trên repo thử, review, bug hunt | Khó | W007-1 đến W007-4 | Đang làm · review độc lập lần 1 xong. Còn: các ca trên repo thử, kể cả "Re-run failed jobs" |
| W007-6 | Sửa các lỗi do review lần 1 tìm ra | Khó | W007-1 đến W007-4 | Xong · #32, #33 (main). Thử trên GitHub ở W007-5 |
| W007-7 | Sửa các lỗi do bug hunt tìm ra | Vừa | W007-6 | Đã merge (#49, testing), thiếu review độc lập |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

W007-1, W007-3 và W007-4 làm song song được. Task High: Owner duyệt kế hoạch này trước khi giao gói đầu tiên.

### W007-1 · Janitor không nhả khoá của run còn chạy

- **Nhánh:** `fix/TASK-007-w1-janitor`
- **Được sửa:** `scripts/ai/janitor.sh`, `tests/ai/janitor.bats`
- **Đọc trước:** toàn bộ `janitor.sh`, `tests/ai/helper.bash`.

Hành vi cần có:

| Trạng thái run | Chưa quá TTL | Quá TTL |
|---|---|---|
| `completed` hoặc 404 | Nhả khoá *(như cũ)* | Nhả khoá *(như cũ)* |
| Còn chạy | Giữ *(như cũ)* | **Giữ**, in `::error::`, thoát 1 |
| API lỗi khác | Giữ, thoát 1 *(như cũ)* | **Giữ**, in `::error::`, thoát 1 |

1. Test "quá TTL dù run còn chạy: nhả khoá" (`janitor.bats:52`) kiểm hành vi cũ. Gói này **cho phép** đổi test đó thành "giữ khoá, thoát 1, issue vẫn `ai:running`", trong commit riêng, ghi lý do. Chạy và thấy đỏ.
2. Thêm test: quá TTL và API trả 500 thì giữ khoá.
3. Sửa đoạn 50–52: quá TTL mà chưa có `reason` thì in lỗi kèm run ID và câu "Owner huỷ run này, lần janitor sau sẽ dọn", tăng `errors`, coi issue là đang sống.
4. Không comment lên issue, vì janitor chạy nhiều lần và sẽ lặp lại.

**Kiểm:** `tests/ai/janitor.bats` đạt hết.

### W007-2 · TTL cho hai vòng

- **Nhánh:** `fix/TASK-007-w2-ttl`
- **Được sửa:** `.github/workflows/agent.yml` (dòng 44–46), file mới `tests/ai/ttl.bats`, `docs/DOMAIN.md` (BR-008, "State transitions", "Calculations", kịch bản "run bị kill")

1. Viết test trước, đang đỏ vì 3000 < 4500:
   ```bash
   #!/usr/bin/env bats
   @test "TTL du cho hai vong agent va verify, cong 10 phut du" {
     f="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"
     t() { awk -v j="  $1:" '$0==j {in_job=1; next} /^  [a-z_0-9]+:$/ {in_job=0} in_job && /timeout-minutes:/ {print $2; exit}' "$f"; }
     need=$(( ( $(t gate) + 2 * ($(t agent) + $(t verify)) + $(t publish) + $(t finalize) + 10 ) * 60 ))
     ttl="$(sed -nE 's/^  LOCK_TTL_SECONDS: "([0-9]+)"$/\1/p' "$f")"
     [ "$ttl" -ge "$need" ]
   }
   ```
2. Đặt `LOCK_TTL_SECONDS: "4500"` và sửa chú thích phép tính: 5 + 2 × (15 + 10) + 5 + 5 = 65, cộng 10 phút dư.
3. Cập nhật DOMAIN theo hành vi mới của W007-1 và TTL 4500 giây.

**Kiểm:** test đỏ trước, xanh sau.

### W007-3 · Một nhãn trạng thái duy nhất

- **Nhánh:** `fix/TASK-007-w3-labels`
- **Được sửa:** `scripts/ai/gate.sh`, `scripts/ai/finalize.sh`, `tests/ai/gate.bats`, `tests/ai/finalize.bats`

1. Test đỏ trước: issue đang có `ai:failed`, gắn `ai:plan` và gate chạy được thì `ai:failed` bị gỡ. Làm tương tự với `ai:done`.
2. `gate.sh`, ngay trước dòng gắn `ai:running`: gỡ `ai:done` và `ai:failed`, dùng đúng mẫu `label_remove ... || (( $? == 4 ))` như dòng 72.
3. `finalize.sh`: khi thành công, thêm comment một dòng ghi chế độ và link run, ví dụ "AI đã xong (plan). Run: ...". Nhờ vậy biết `ai:done` là xong SPEC hay xong code.
4. Test "success: ... không comment" (`finalize.bats:15`) được phép đổi thành "có một comment ghi chế độ", trong commit riêng.

**Kiểm:** hai file test đạt hết. Trường hợp bị từ chối hoặc đang bận: nhãn kết quả cũ giữ nguyên.

### W007-4 · `pr.sh`: tìm hoặc tạo PR

- **Nhánh:** `feat/TASK-007-w4-pr`
- **Được sửa:** file mới `scripts/ai/pr.sh`, `tests/ai/pr.bats`; `tests/ai/fixtures/gh` (thêm endpoint `pulls`)
- **Đọc trước:** CONTRACTS §1, §7; `lock.sh` làm mẫu phong cách.

`pr.sh ensure <mode> <issue> <branch> <patch_sha256> <base_sha> <title> <body-file>`:

1. Lấy PR đang mở: `repos/$REPO/pulls?state=open&per_page=100`, có phân trang. Chỉ xét PR có `head.repo.full_name` bằng `$REPO` và `head.ref` bắt đầu bằng `ai/<mode>-<issue>-`.
2. Nội dung PR do script tạo luôn có một dòng ẩn ở cuối: `<!-- ai-patch:<patch_sha256> base:<base_sha> -->`.
3. Có PR trùng cả hai giá trị: in số PR, thoát 0, không tạo mới. Có PR mở nhưng khác giá trị: thoát 6. Không có: tạo PR vào nhánh mặc định, in số.
4. Test tối thiểu: chưa có PR; PR trùng; PR khác nội dung; `ai/plan-4-` không khớp issue 42; PR từ fork cùng tên nhánh bị bỏ qua; API lỗi thì thoát 1 và không tạo.

**Kiểm:** gọi hai lần liên tiếp với cùng tham số chỉ tạo một PR.

### W007-5 · Kiểm trên repo thử, review, bug hunt

- **Dùng repo thử.** Người review khác người viết, model mạnh hơn.

1. Đổi SHA platform ở repo thử sang bản mới.
2. Huỷ run giữa chừng; chạy lại; gắn nhãn khi issue đang `ai:failed`. Sau mỗi ca, kiểm ref khoá và nhãn.
3. Ca quá TTL khi run còn chạy chỉ kiểm bằng Bats; tạo thật phải chờ hơn 75 phút. Ghi rõ như vậy trong Báo cáo.
4. Review độc lập, bug hunt, xử lý phát hiện.

**Kiểm:** link run từng ca.

## Verification
- Tests: `tests/ai/`; mỗi hành vi đổi có test đỏ trước.
- Commands: `CLAUDE.md` §2.
- Manual: W007-5.

## Risk / rollback
- Risk: janitor không nhả nữa nên một run treo sẽ chặn hàng đợi tới khi nó dừng.
- Mitigation: mọi job có `timeout-minutes`, nên run tự kết thúc; Owner có thể huỷ run.
- Rollback: repo sản phẩm trả SHA platform về bản trước.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).

- Báo cáo W007-1 đến W007-4 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review): PR #16, #18, #20, #21.
  - Janitor giữ khoá khi run còn chạy (ADR-009); TTL 4500 giây; mỗi issue một nhãn `ai:*`; `pr.sh` không tạo PR trùng.
  - `pr.sh` cần env `PR_AUTHOR` (login của bot App); W009-4 phải truyền.
  - Giới hạn chấp nhận: người có quyền ghi sửa được thân PR do App tạo. Người đó vốn đã push được code.
  - Chưa chạy: hành vi thật trên GitHub, review độc lập và bug hunt (W007-5).

- Review độc lập lần 1 (2026-12-22, subagent, bản `3c116e8`): **Request changes**, gồm cả phạm vi TASK-003. Chưa chạy skill `bug-hunter`.
  - High: "Re-run failed jobs" dùng lại output cũ của `gate`, nên `agent` và `publish` chạy khi không giữ khoá; `finalize` sửa nhãn dù khoá thuộc run khác.
  - Medium: mọi lỗi 422 bị hiểu là "đang bận"; bash thực thi lệnh nằm trong metadata khoá; gate dừng giữa chừng thì issue không có thông báo; sổ cái ngừng ghi ở khoảng 98 KB.
  - Low: nhãn kết quả lỗi thì issue mất hết nhãn; lỗi mạng không để lại log.
  - Supervisor đối chiếu ba lỗi đầu với code: đúng. Đang sửa ở gói W007-6 (khoá) và cùng W008-3 (sổ cái). W007-5 phải thử thêm "Re-run failed jobs".

- Báo cáo W007-6, phần 1: lỗi 1 đến 3 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review):
  - Đã đổi: `scripts/ai/{gate,finalize,lock}.sh`, `.github/workflows/agent.yml`, `tests/ai/{finalize,gate,lock}.bats`, `tests/ai/workflow.bats` (mới), `docs/DOMAIN.md`, `docs/ARCHITECTURE.md`.
  - Test đỏ trước khi sửa: finalize "khoá thuộc run khác", "không có khoá", "inspect lỗi một lần", "inspect lỗi kéo dài"; gate "đường chính" (output `attempt`); hai test workflow; lock "422 mà không đọc được khoá", "502 nhưng khoá của mình", hai test metadata độc.
  - Sửa hai test cũ, mỗi cái một commit riêng: `8ae57fb` (test chốt hành vi sai) và `f14f13e` (thêm `seed_lock` trong vòng lặp, assertion giữ nguyên).
  - Đã chạy (macOS): toàn bộ `tests/` bằng bats 1.13.0, `bash scripts/check.sh`, ShellCheck 0.11.0.1, actionlint 1.7.12 (qua `uvx`, kèm ShellCheck), zizmor 1.33.1 `--offline .github`: đạt.
  - Chưa chạy và lý do: hành vi thật trên GitHub, kể cả "Re-run failed jobs" (W007-5); actionlint qua Docker (máy không chạy Docker).
  - Điều bất thường hoặc cần quyết định: "Re-run all jobs" khi khoá cũ còn thì gate báo bận và gỡ nhãn; chờ janitor dọn rồi gắn lại nhãn (W007-5 cần thử). Mục 4 đến 7 nằm ở PR tiếp theo.

- Báo cáo W007-6, phần 2: mục 4 đến 7 (2026-12-22, phiên Claude Code):
  - Đã đổi: `scripts/ai/{janitor,finalize,common}.sh`, `tests/ai/{janitor,finalize,lock,gate}.bats`, `tests/ai/fixtures/gh` (GET nhãn của issue, lỗi mạng `net`), `docs/DOMAIN.md`.
  - Test đỏ trước khi sửa: ba test khoá mồ côi của janitor; finalize "gắn nhãn kết quả lỗi"; gate "lỗi mạng".
  - Test bù ở mục 7 xanh ngay; mỗi test đỏ khi cấy lỗi tương ứng.
  - Mục 5 ở janitor giữ như cũ: "gắn nhãn trước rồi mới gỡ `ai:running`" mâu thuẫn với "chỉ gắn `ai:failed` khi chính janitor gỡ được `ai:running`". Gắn lỗi ở đó thì issue mất nhãn trạng thái. Đề xuất: khi gắn lỗi thì gắn lại `ai:running` để lần sau dọn.
  - Giới hạn: janitor nhả khoá rồi mới đọc nhãn; đọc lỗi thì thoát 1 và lần sau không còn khoá để biết issue đó.
  - Chưa chạy: hành vi thật trên GitHub (W007-5).

- Bug hunt (2026-12-23, hai phiên Claude Code, Opus): làm thủ công, ba lượt trong cùng một phiên (tìm, tự bác bỏ, kết luận), không dùng skill `bug-hunter`. Owner chấp nhận bug hunt thủ công ngày 2026-12-23.
  - Phạm vi: `gate.sh`, `lock.sh`, `janitor.sh`, `pr.sh`, `common.sh` tại `69e8d69`. 7 xác nhận, đều Thấp (6 có test đỏ, 1 đọc code); 2 bị bác bỏ.
  - `finalize.sh` do phiên giám sát săn thủ công tại `c17cc5b`: 1 xác nhận, trùng phát hiện 1; phần usage và sổ cái chỉ đọc code.
  - Bị bác bỏ: `lock.sh` tạo ref xong mà trả 502 vẫn nhận là đã lấy; `release-stale` không xoá nhầm khoá của run mới, vì chỉ janitor xoá khoá của run đã kết thúc và mỗi lúc chỉ một janitor chạy.
  - Xử lý: 5 phát hiện sửa ở W007-7. Hai phát hiện còn lại:
    - Giới hạn, không sửa: gate lỗi trước khi có khoá (đọc quyền lỗi, hoặc khoá vừa được nhả sau khi nhận 422) thì nhãn kích hoạt nằm lại và không có comment. Người dùng gỡ rồi gắn lại nhãn.
    - Đổi `LOCK_REF` phải sửa cả hai workflow: sửa tài liệu ở gói khác.

- Báo cáo W007-7 (2026-12-23, phiên Claude Code, Opus; chờ review):
  - Đã đổi: `scripts/ai/{janitor,gate,pr}.sh`, `tests/ai/{janitor,gate,pr}.bats`, `docs/DOMAIN.md` (BR-008, Edge cases).
  - Janitor: issue `ai:running` không giữ khoá thì chờ 30 giây một lần rồi đọc lại khoá, còn kẹt mới dọn. Sau khi nhả khoá mồ côi thì đọc lại khoá; run mới của chính issue đã lấy thì bỏ qua. Xoá khoá lỗi thì không đổi nhãn nào.
  - Gate gỡ `ai:done`, `ai:failed` trước, nhãn kích hoạt sau. `pr.sh` tìm lại PR một lần khi lệnh tạo báo lỗi.
  - Test đỏ trước khi sửa (test mới trên script tại `69e8d69`): janitor 8/29, gate 1/21, pr 1/20. Sau khi sửa: đủ 29, 21, 20.
  - `bash scripts/check.sh` đạt; ShellCheck, actionlint, zizmor chạy riêng, đều sạch. 15 đột biến ở ba script đều bị test bắt.
  - Giới hạn còn lại:
    - `finalize` mất hơn 30 giây từ lúc nhả khoá tới lúc gỡ `ai:running` thì vẫn bị đánh dấu nhầm.
    - Người dùng gắn lại nhãn đúng giữa lần đọc khoá cuối và lời gọi gỡ nhãn: còn khoảng một lời gọi API.
    - Danh sách PR có thể chưa có PR vừa tạo; khi đó `pr.sh` vẫn báo lỗi.
    - Gate bị giết trước khi gỡ nhãn kích hoạt mà `finalize` vẫn chạy: nhãn kích hoạt nằm lại cạnh `ai:failed` (có test). Gỡ rồi gắn lại nhãn để chạy lại.
    - Gỡ `ai:done` cũ bị lỗi API và `finalize` cũng không chạy: issue còn `ai:done` của lần trước.
  - Chưa chạy: Linux, Bash 5, GitHub thật (W007-5).

### Đối chiếu AC (2026-12-23, chờ Supervisor quyết định)

Đọc từng test tại `testing` (`df91ab1`). Người lập bảng đã viết W007-1, W007-2, W007-3, nên bảng này không thay cho review độc lập. Mã ca A và C nằm ở [RUNBOOK 3.3 và 3.4](../RUNBOOK.md#33-cài-đặt-đúng-chưa-không-gọi-model).

| AC | Phần | Bằng chứng | Kết luận |
|---|---|---|---|
| AC1 | Run quá hạn còn chạy: giữ khoá, báo lỗi rõ | `janitor.bats:52`, `:97` | Đạt trong Bats; không có ca GitHub cho phần quá hạn |
| AC1 | Run đã dừng: nhả khoá, `ai:failed` | `janitor.bats:18`, `:31`, `:136`; lỗi API thì giữ khoá: `:107` | Đạt trong Bats; chờ ca A8, A9 |
| AC2 | Chạy lại thì dùng lại PR | `pr.bats:41`, `:49`, `:102`, `:200` | Đạt trong Bats; chờ ca C3 |
| AC3 | Một nhãn trạng thái | `gate.bats:109`, `finalize.bats:97`, `janitor.bats:168` | Đạt trong Bats, trừ giới hạn đã ghi: gate bị giết sớm thì nhãn kích hoạt nằm cạnh `ai:failed` (`gate.bats:227`). Chờ ca A7 |
| AC3 | TTL đủ hai vòng | `ttl.bats:14` | Đạt trong Bats |
| AC4 | Review độc lập | Lần 1 xong, sửa ở #32, #33 | Chưa đủ: W007-7 (#49) thiếu review độc lập |
| AC4 | Bug hunt | Bug hunt thủ công, ghi ở trên | Đã làm |
