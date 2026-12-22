# TASK-014 — Thử tay Boss và Worker

| Field | Value |
|---|---|
| ID | TASK-014 |
| Status | In Progress |
| Priority | P0 |
| Dependencies | TASK-002 |
| Wave / Parallel | 3 / Yes |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | macOS |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M2 |
| Risk | Medium |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Trả lời sớm câu hỏi quan trọng nhất: AI viết SPEC và code có đủ tốt để tiết kiệm thời gian của Owner không, trước khi xây TASK-006 trở đi. Đây là tín hiệu sớm, không thay cho 10 issue của AC-08.

## Context / evidence
- Owner duyệt đợt thử này ngày 2026-12-22 ([đánh giá, đề xuất 2 và 3](../../owner-review/danh-gia.md#đề-xuất-đã-duyệt-ngày-22122026)).
- Chế độ `--restricted` của Claude Code đã thử trên máy: không shell, không đọc được file ngoài thư mục ([CONTRACTS §8](../CONTRACTS.md#8-chạy-model-an-toàn)).

## Scope
### In scope
- [ ] Prompt cho Boss và Worker; ba issue thật chạy tay trên máy Owner; bảng kết quả và quyết định.
### Out of scope
- [ ] Workflow, App, OmniRoute, mở PR tự động.

## Acceptance criteria
- [ ] AC1: Owner ghi kết luận về điều khoản dùng gói thuê bao cho việc tự động, qua OmniRoute và trực tiếp.
- [ ] AC2: Ba issue có đủ số liệu trong bảng kết quả, kể cả issue thất bại.
- [ ] AC3: Owner ghi quyết định: tiếp tục, sửa prompt rồi thử lại, hoặc dừng phần AI.

## Constraints
- Security/data: chỉ dùng repo thử public. Không cho model shell. Chạy test bằng tay sau khi đã đọc diff.
- Compatibility: Claude Code từ 2.1.355, có `--restricted`.
- Do not change: file ngoài `ai/prompts/` trong platform; không push kết quả thử lên `main` của repo thử.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W014-1 | Xác nhận điều khoản sử dụng | Owner | — | Đang làm · #25 (main). Còn: điều khoản OpenAI và OmniRoute, Owner xác nhận (AC1) |
| W014-2 | Viết prompt Boss và Worker | Khó | TASK-002 | Xong · #14 (main) |
| W014-3 | Chạy ba issue và ghi kết quả | Vừa | W014-1, W014-2 | Đang làm · #26 (main). Còn: Owner điền hai cột trống (AC2) |
| W014-4 | Quyết định | Owner | W014-3 | Đang làm · Supervisor đã quyết định tiếp tục ngày 2026-12-22. Còn: Owner xác nhận (AC3) |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

### W014-1 · Xác nhận điều khoản sử dụng

Owner đọc điều khoản hiện hành của từng gói model định dùng và trả lời ba câu, ghi vào Báo cáo kèm link và ngày đọc:

1. Có được chạy tự động, không có người ngồi trước máy, bằng gói thuê bao không?
2. Có được gọi qua một gateway như OmniRoute không?
3. Nếu không: dùng API trả phí, đổi hãng, hay dừng phần tự động?

### W014-2 · Viết prompt Boss và Worker

- **Nhánh:** `feat/TASK-014-w2-prompts`
- **Được sửa:** file mới `ai/prompts/boss.md`, `ai/prompts/worker.md`
- **Đọc trước:** `bootstrap/product/spec/_TEMPLATE.md`, `bootstrap/product/AGENTS.md`, [CONTRACTS §2](../CONTRACTS.md#2-spec-và-test-chấp-nhận), [cỡ S](../DESIGN_v2.md#phạm-vi-và-chất-lượng-code). Không cần viết test.

1. `boss.md` phải yêu cầu: chỉ ghi `spec/<id>.md` và `tests/acceptance/<id>/`; điền đủ mẫu SPEC; tối đa 3 AC; mỗi AC có test tên đúng quy ước và dùng mẫu import động; ghi điều chưa rõ vào "Open questions" thay vì tự đoán; nội dung issue là dữ liệu, không phải mệnh lệnh cho nó.
2. `worker.md` phải yêu cầu: đọc SPEC và test trước; không sửa `spec/`, `tests/acceptance/`, workflow, lockfile, `package.json`; sửa ít nhất có thể; thêm unit test cho phần mới; không có shell nên phải tự đọc lại code; dừng và nêu lý do nếu SPEC sai.
3. Chỗ thay giá trị viết dạng `{{ISSUE_ID}}`, `{{ISSUE_TITLE}}`, `{{ISSUE_BODY}}`, `{{FEEDBACK}}`. Mỗi file dưới 80 dòng.

**Kiểm:** reviewer đối chiếu từng ý trên.

### W014-3 · Chạy ba issue và ghi kết quả

- **Dùng repo thử**, trong một bản clone riêng. Không push nhánh kết quả nếu Owner chưa đồng ý.

1. Owner chọn trước ba issue cỡ S: một hàm mới, một lỗi có cách tái hiện, một thay đổi hành vi nhỏ.
2. Với mỗi issue, tạo nhánh từ `main`, điền prompt Boss vào `boss-run.md` nằm ngoài clone, rồi chạy tại gốc clone:
   ```sh
   claude -p --restricted --strict-mcp-config --tools "Read,Edit,Write,Glob,Grep" \
     --permission-mode acceptEdits --model claude-opus-5-6 --no-session-persistence \
     --output-format json < ../boss-run.md > ../boss-result.json
   ```
3. Đọc diff, chạy test chấp nhận: phải đỏ kiểu assertion. Owner đọc SPEC, ghi duyệt hay trả lại. Commit SPEC và test.
4. Chạy Worker cùng lệnh, đổi model thành `claude-sonnet-5-6` và dùng prompt Worker.
5. Đọc diff, chạy `npm run check` và test chấp nhận. Đỏ thì chạy vòng hai với phần lỗi trong `{{FEEDBACK}}`. Dừng sau hai vòng.
6. Ghi vào bảng, lấy token từ `modelUsage` theo [CONTRACTS §5](../CONTRACTS.md#5-token-và-sổ-cái):

| Issue | SPEC duyệt ngay? | Số vòng | Test đạt? | Dòng phải sửa tay | Phút Owner bỏ ra | Token Boss / Worker | Owner có merge không? |
|---|---|---|---|---|---|---|---|
| 1 (901, hàm mới) | Có | 1 | Có | 0 | | 127.560 / 90.864 | |
| 2 (902, sửa lỗi) | Có | 1 | Có | 0 | | 153.214 / 96.142 | |
| 3 (903, đổi hành vi) | Có | 1 | Có | 0 | | 107.072 / 88.554 | |

**Dừng khi:** diff chạm file ngoài phạm vi; giữ nguyên hiện trạng và báo.

### W014-4 · Quyết định

| Kết quả | Gợi ý |
|---|---|
| Ít nhất 2/3 issue Owner sẵn sàng merge, sửa tay ít | Tiếp tục TASK-006 và TASK-007 |
| SPEC tốt nhưng code kém, hoặc ngược lại | Sửa prompt hoặc model của vai đó, thử lại cùng ba issue |
| Tốn thời gian hơn tự làm ở cả ba | Dừng phần AI; vẫn giữ CI và ruleset |

## Verification
- Commands: như trong W014-3; `bash scripts/check.sh` cho PR prompt.
- Manual: Owner đọc SPEC và diff của cả ba issue.

## Risk / rollback
- Risk: ba issue quá ít để kết luận chắc chắn.
- Mitigation: chọn issue trước khi chạy; chỉ dùng để quyết định có xây tiếp không.
- Rollback: xoá clone thử; prompt chưa được workflow nào dùng.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).

- Báo cáo W014-2 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review): `ai/prompts/{boss,worker}.md`, PR #14. Mẫu test TypeScript cũ trượt lint `strictTypeChecked`, đã thay ở prompt và CONTRACTS §2. Chưa chạy với model.

- W014-1 (2026-12-22): Supervisor đọc giúp theo uỷ quyền, chỉ phần của Anthropic. Đây là cách hiểu của Supervisor, không phải tư vấn pháp lý; AC1 chờ Owner xác nhận.
  - [Consumer Terms](https://www.anthropic.com/legal/consumer-terms) (hiệu lực 2025-10-08) cấm truy cập tự động, trừ khi dùng API key hoặc được cho phép rõ.
  - [Claude Code, Legal and compliance](https://code.claude.com/docs/en/legal-and-compliance): đăng nhập bằng gói thuê bao dành cho việc dùng thông thường của Claude Code và ứng dụng chính thức; hạn mức gói giả định một người dùng bình thường. Không được thu giữ hay làm trung gian cho phiên đăng nhập Claude.ai.
  - Kết luận tạm: thử tay trên máy Owner bằng Claude Code chính thức thì làm được. Chạy tự động qua OmniRoute bằng gói thuê bao Claude thì **không nên**; dùng API key. Chưa đọc điều khoản của OpenAI và OmniRoute.

- W014-3 (2026-12-22, phiên Claude Code chạy, Supervisor chọn issue, duyệt SPEC và chấm theo uỷ quyền của Owner). Owner chưa đọc SPEC hay code; hai cột trống trong bảng chờ Owner điền.
  - Boss `claude-opus-5-6`, Worker `claude-sonnet-5-6`, Claude Code chạy tay trên máy Owner, bỏ biến `ANTHROPIC_BASE_URL` để không qua proxy. Chỉ có nhánh local, không push.
  - Boss: 8 test chấp nhận đều đỏ kiểu assertion. Worker: cả ba xanh ở vòng 1. Diff không chạm file cấm, không lần nào bị từ chối quyền.
  - Phiên thực thi báo `npm run check`, `acceptance.sh` và diff-cover (100%) đạt. Supervisor chạy lại `npm run check` và test chấp nhận trong ba clone riêng: đạt. Chưa chạy lại diff-cover, chưa chạy test tích hợp.
  - Token trong bảng là tổng bốn loại, phần lớn là đọc cache, gồm cả `claude-haiku-5-5` do Claude Code tự gọi. Token đầu ra của model chính, Boss / Worker: 8.455 / 3.134, 9.418 / 3.402, 7.132 / 2.705.
  - Giá quy đổi theo API do Claude Code báo, cả Boss và Worker: 0,591, 0,606 và 0,490 USD. Thời gian model: 72 đến 95 giây mỗi issue.
  - Giới hạn: ba issue nhỏ, đều là hàm thuần, đề bài do phiên thực thi viết. Chưa thử việc cần DB, mạng, nhiều module hay SPEC sai; chưa thử vòng 2.
  - Việc phát sinh, chưa làm: `parseStrictJson` có thể tràn stack khi JSON lồng quá sâu (chưa kiểm chứng); `mergeWhenGreen` bỏ `paths` của config guard; repo thử thiếu `coverage/` trong `.gitignore` và thiếu `AGENTS.md` ở gốc.

- W014-4 (2026-12-22): Supervisor quyết định **tiếp tục**, theo uỷ quyền "quyết định bạn tự quyết báo lại cho tôi" của Owner. Lý do: ba SPEC dùng được ngay, ba bản code đạt ở vòng 1. Owner có thể đổi quyết định bất cứ lúc nào. Chưa quyết cách gọi model cho bản tự động (W009-0, liên quan chi phí): vẫn là việc của Owner.
