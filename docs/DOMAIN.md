# DOMAIN — Business Language and Rules

## Domain summary

Trên repo sản phẩm, Owner giao việc lập trình cho AI qua issue GitHub. Nhãn trên issue vừa là lệnh, vừa là trạng thái. Mỗi lúc chỉ một task chạy, giữ bằng một khoá. Mọi kết quả của AI đi qua cổng người (duyệt SPEC, merge PR) và cổng máy (`ci-gate`).

[Workflow](../.github/workflows/agent.yml) có hai chế độ: `ai:plan` để Boss viết SPEC và test, `ai:build` để Worker viết code, tối đa hai vòng. Nhãn `ai:done` nghĩa là đã có PR chờ Owner, chưa phải đã merge. Luồng này chưa chạy trên GitHub thật. Số issue của repo sản phẩm độc lập với mã `TASK-NNN` dùng để theo dõi phát triển platform.

## Glossary

| Term | Definition | Notes |
|---|---|---|
| Task | Một issue được giao cho AI bằng nhãn | Số issue là ID của task trong sổ cái |
| Platform | Repo `agent-platform` (repo này) | Repo sản phẩm gọi sang, pin theo SHA |
| Repo sản phẩm | Repo mà AI viết code vào | Monorepo TypeScript + Python |
| SPEC | `spec/<id>.md` trong repo sản phẩm, do Boss viết, Owner duyệt | Front-matter `status: approved \| done` |
| AC | Tiêu chí chấp nhận đánh số trong SPEC | Mỗi AC ánh xạ tới test chấp nhận |
| Test chấp nhận | `tests/acceptance/<id>/`, viết trước code, bị khoá khi build | Agent không được sửa |
| Khoá | Ref `refs/locks/ai` | Tạo ref trùng nhận 422, nên khoá là nguyên tử |
| Vùng tin cậy | `agent` / `verify` / `publish`: mỗi vùng là một job trên máy ảo riêng, với quyền riêng | `DESIGN_v2.md` "Ba vùng tin cậy" |
| Sổ cái | `ledger/YYYY-MM.jsonl` trên nhánh `ledger` | [finalize](../scripts/ai/finalize.sh) cố ghi một dòng cho run đã lấy khoá. Có thể thiếu dòng nếu ghi lỗi (BR-010) |
| Boss / Worker / Spec critic / Reviewer | Các vai của model | `DESIGN_v2.md` "Phân vai model" (từ GĐ3). Spec critic mặc định tắt (ADR-007) |

## Core entities

| Entity | Meaning | Important attributes | Relationships |
|---|---|---|---|
| Task (issue) | Việc giao cho AI | number, nhãn, author_association, body (hash lúc gắn nhãn) | 0..1 khoá; nhiều dòng sổ cái |
| Khoá | Quyền chạy độc quyền | `run_id`, `issue`, `mode`, `started_at`, `ttl` | Thuộc đúng 1 run |
| Run | Một lần chạy `agent.yml` | `run_id`, kết quả các job | Giữ 0..1 khoá |
| Dòng sổ cái | Kết quả một run | `ts, task, mode, run_id, attempt, result, reason, duration_s, role, model, tokens, cost_usd, rounds, verify_result, merged, manual_edit, reverted, usage` | Thuộc 1 task |

Không tự suy ra database schema từ bảng khái niệm này.

## Business rules

| ID | Rule | Preconditions | Expected outcome | Example/test |
|---|---|---|---|---|
| BR-001 | Chỉ nhãn `ai:plan` / `ai:build` kích hoạt task | — | Nhãn khác: không gọi API | `tests/ai/gate.bats` "nhãn khác" |
| BR-002 | `AI_ENABLED` phải là `true` | — | Khác `true`: bỏ qua, không khoá | gate.bats "AI_ENABLED" |
| BR-003 | Người gắn nhãn phải có quyền write, maintain hoặc admin | — | Quyền read/none: bỏ qua, không comment | gate.bats "quyền read" |
| BR-004 | Chỉ nhận issue do OWNER viết | Qua BR-001..003 | Từ chối kèm comment, gỡ nhãn | gate.bats "không do OWNER" |
| BR-005 | Mỗi lúc chỉ một task giữ khoá | — | Task thứ hai: comment "đang bận", gỡ nhãn kích hoạt. 422 mà không đọc được khoá là lỗi, không phải bận; lỗi khác nhưng khoá mang run_id của mình là đã lấy | lock.bats, gate.bats "đang bận" |
| BR-006 | Chỉ run giữ khoá được nhả khoá | — | Run khác: thoát 5, không xoá | lock.bats "release bởi run khác" |
| BR-007 | Khoá đã lấy thì luôn được nhả: `finalize` nhả trước khi làm việc khác | `locked=true` | Nhãn hay sổ cái lỗi vẫn không giữ khoá | finalize.bats "gắn nhãn lỗi" |
| BR-012 | Chỉ run giữ khoá được đổi nhãn kết quả; job không được chạy lại lẻ | "Re-run failed jobs" giữ output cũ của gate | agent, verify, publish dừng đỏ khi `run_attempt` khác attempt của gate; `finalize` không giữ khoá thì không đụng nhãn, thoát 1 | workflow.bats, finalize.bats "không có khoá" |
| BR-008 | Janitor chỉ dọn khoá của run đã kết thúc hoặc không còn | Run `completed` hoặc API trả 404 | Comment lý do, issue → `ai:failed`, rồi mới xoá ref (kể cả khi chưa có `ai:running`). Không đụng nhãn nếu đã có kết quả và không còn nhãn kích hoạt; còn `ai:running` cạnh đúng một kết quả thì chỉ gỡ `ai:running`. Ngay trước khi đổi nhãn, khoá hoặc run (trạng thái, attempt) đã khác thì để lần sau. Comment hay đổi nhãn lỗi: giữ khoá, thoát 1, lần sau làm lại; quá `started_at + ttl` thì vẫn xoá ref. Quá `started_at + ttl` mà run còn chạy hoặc không hỏi được: giữ khoá, báo `::error::`, thoát 1 | janitor.bats |
| BR-009 | Body issue được chốt hash lúc gắn nhãn | Qua gate | Output `body_sha256`; các bước sau chỉ dùng bản này | gate.bats "đường chính" |
| BR-010 | Lỗi sổ cái không làm hỏng task | — | Chỉ cảnh báo | finalize.bats "sổ cái lỗi" |
| BR-011 | SPEC `approved`: test chấp nhận phải đỏ; `done`: phải xanh | Có `tests/acceptance/<id>/` | Sai kỳ vọng thì `ci-gate` đỏ | `tests/ci/acceptance.bats` |

## State transitions

Nhãn của issue (`ai:*`):

| Entity | Current state | Event/condition | Next state | Actor |
|---|---|---|---|---|
| Task | (không nhãn) / `ai:done` / `ai:failed` | Owner gắn `ai:plan` hoặc `ai:build` | `ai:plan` / `ai:build` | Owner |
| Task | `ai:plan` / `ai:build` | gate lấy được khoá | `ai:running` (gỡ nhãn kích hoạt, `ai:done`, `ai:failed`) | gate |
| Task | `ai:plan` / `ai:build` | Đang bận, hoặc issue không do OWNER viết | (gỡ nhãn kích hoạt) | gate |
| Task | `ai:running` | Có vòng đạt và job `publish` đã mở hoặc tìm thấy PR | `ai:done` (gỡ `ai:failed`) + comment chế độ và link run | finalize |
| Task | `ai:running` | Không vòng nào đạt, có job lỗi hoặc bị huỷ | `ai:failed` (gỡ `ai:done`) + comment lý do | finalize |
| Task | `ai:running` | Run giữ khoá đã kết thúc hoặc không còn, hoặc issue không giữ khoá | `ai:failed` (gỡ `ai:done`) + comment | janitor |
| Task | `ai:running` cùng đúng một trong `ai:done`, `ai:failed` | Như dòng trên: `finalize` đã xong nhưng gỡ `ai:running` lỗi | Giữ kết quả, gỡ `ai:running`, không comment | janitor |
| Task | `ai:plan` / `ai:build` / (không nhãn) | Khoá mồ côi của issue bị dọn mà chưa có `ai:running` (gate chết giữa chừng) | `ai:failed` (gỡ nhãn kích hoạt, `ai:done`) + comment | janitor |
| Khoá | không có | gate `acquire` | có (run_id của run) | gate |
| Khoá | có | `finalize` của đúng run, hoặc janitor (khi run đã kết thúc hoặc không còn) | không có | finalize / janitor |

## Calculations

| Name | Formula | Units/precision | Rounding | Boundary cases |
|---|---|---|---|---|
| TTL khoá | hai vòng agent + verify: 5 + 2 × (15 + 30) + 5 + 5 = 105 phút, + 10 phút dư | giây (6900) | — | Đổi timeout job thì phải đổi `LOCK_TTL_SECONDS` trong `agent.yml` |
| Quá hạn | `now > started_at + ttl` | giây epoch | — | Đúng bằng hạn thì chưa quá hạn |
| duration_s | `now − started_at` lúc finalize | giây | — | `null` nếu khoá không thuộc run này hoặc không đọc được |

## Edge cases

- Missing/invalid input: tên người gắn nhãn sai định dạng thì bỏ qua; `RESULT` lạ thì finalize thoát 2 mà không động vào gì.
- Duplicate request: gắn hai nhãn gần nhau thì một run lấy khoá, run kia báo bận.
- Concurrent updates: sổ cái thử lại khi gặp 409. Janitor đọc danh sách `ai:running` *trước* khi đọc khoá, và chỉ gắn `ai:failed` nếu chính nó gỡ được `ai:running`. Issue `ai:running` mà không giữ khoá có thể do `finalize` đang chạy dở: janitor chờ 30 giây rồi đọc lại khoá, còn kẹt mới dọn; nhãn và khoá được đọc lại trước từng issue.
- Khoá mồ côi: khoá còn thì run mới chưa vào được, nên janitor comment và đổi nhãn trước, xoá ref sau. Dừng ở bước nào thì lần sau cũng làm tiếp được. Comment mang marker theo sha khoá để không lặp; chỉ tính marker trong comment của bot, vì ai cũng đọc được sha.
- Metadata khoá sai kiểu: `lock.sh inspect` thoát 1 và không in gì; khoá kẹt tới khi Owner xoá tay `refs/locks/ai`.
- `finalize` gắn nhãn kết quả trước, thành công mới gỡ `ai:running` và kết quả cũ. Với issue không có khoá, `janitor` gỡ `ai:running` trước, vì việc gỡ được là cách nó biết `finalize` chưa xử lý; gắn `ai:failed` lỗi ở đó thì issue mất nhãn trạng thái và chỉ còn log lỗi.
- Invalid state transition: `finalize` không giữ khoá (khoá của run khác hoặc không có khoá) thì không xoá, không đổi nhãn, thoát 1. Muốn chạy lại thì gắn lại nhãn.
- External dependency unavailable: OmniRoute không phản hồi trong 10 giây thì job agent lỗi, finalize gắn `ai:failed` và nhả khoá.
- Partial completion/recovery: gate lỗi sau khi đã khoá thì vẫn ghi `locked=true`, finalize nhả khoá; nếu không, janitor dọn sau khi run kết thúc. Gate gỡ kết quả cũ trước, nhãn kích hoạt sau, để janitor phân biệt được kết quả của lần trước.

## Domain acceptance scenarios

### Kịch bản nghiệm thu mục tiêu v2.1

| AC | Given | When | Then |
|---|---|---|---|
| AC-01 | Có PR thử | CI đỏ hoặc thiếu lượt duyệt bắt buộc | Không merge được. PR sạch đủ duyệt qua gate. |
| AC-02 | Hai issue hợp lệ, AI bật | Gắn nhãn gần nhau | Một run giữ khoá, issue kia nhận thông báo bận. Khi tắt AI không lấy khoá mới. |
| AC-03 | SPEC approved có test cho từng AC | Test lỗi import hoặc một AC thiếu test | CI chặn. Chỉ lỗi assertion dự kiến được chấp nhận trước build. Khi done mọi test phải xanh. |
| AC-04 | Run cũ còn hoạt động hoặc đã mở PR | Quá TTL hoặc finalize lỗi và chạy lại | Xác nhận run cũ dừng trước khi cấp khoá. Tái sử dụng PR đúng SHA, phục hồi nhãn. |
| AC-05 | Run đang gọi model | Gói thuê bao hết lượt, hết số vòng hoặc thiếu số liệu token | Dừng sạch và ghi lý do, không tự gọi lại. Thiếu token thì báo thiếu, không ghi 0. Đối soát mỗi lần chạy đúng một lần. |
| AC-06 | Owner đã gắn ai:plan | Body issue thay đổi sau sự kiện | Boss dùng bản đã chốt, script kiểm test của từng AC trước khi mở PR. Chỉ SPEC merge trên main mới đủ điều kiện build. |
| AC-07 | Có SPEC approved cỡ S | Worker gửi patch | Từ chối sửa test khoá hoặc SHA lệch. Khi đạt, platform đổi trạng thái trên PR, giữ nguyên AC và chờ Owner merge. |
| AC-08 | Đã chọn trước 10 issue | Có run lỗi, thiếu dữ liệu hoặc PR chưa đủ 14 ngày | Giữ run lỗi trong mẫu, báo phần chưa đo, chưa kết luận nếu thiếu bằng chứng. |

### Scenario: hai nhãn gắn gần nhau

- Given: chưa có khoá; issue #7 và #8 đều do OWNER viết
- When: Owner gắn `ai:plan` cho #7 rồi cho #8 trong vài giây
- Then: một issue sang `ai:running`; issue kia nhận comment "đang bận" và bị gỡ nhãn; không mất task nào

### Scenario: run bị kill giữa chừng

- Given: #7 đang `ai:running` và giữ khoá
- When: runner chết, finalize không chạy
- Then: khi run đã kết thúc, lần janitor kế tiếp (15 phút một lần) xoá khoá và chuyển #7 sang `ai:failed` kèm comment. Run còn treo quá TTL: janitor giữ khoá và báo lỗi để Owner huỷ run

## Open questions

- [TBD - Owner] Issue do người khác viết nhưng Owner muốn giao cho AI: có cần cơ chế cho phép không, hay Owner tự viết lại issue?
