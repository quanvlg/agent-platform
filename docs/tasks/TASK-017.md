# TASK-017 — Reviewer khác hãng

| Field | Value |
|---|---|
| ID | TASK-017 |
| Status | Not Started |
| Priority | P2 |
| Dependencies | TASK-016 |
| Wave / Parallel | 12 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M6 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Một model của hãng khác đọc PR, đối chiếu từng AC và nêu bằng chứng. Chỉ tư vấn, không chặn merge.

## Context / evidence
- Chỉ làm khi TASK-015 chọn. Thiết kế: [DESIGN_v2 `review.yml`](../DESIGN_v2.md#cổng-chất-lượng).

## Acceptance criteria
- [ ] AC1 (F-04): Bắt được lỗi gieo sẵn; tỷ lệ báo động giả dưới ngưỡng Owner duyệt.
- [ ] AC2 (F-04): Reviewer lỗi hoặc hết lượt không chặn merge.
- [ ] AC3: Diff chứa lệnh dụ model không làm lộ key và không đổi được định dạng kết quả.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W017-1 | Chọn model, xác nhận điều khoản, cấp key riêng | Owner | TASK-015 | Chờ |
| W017-2 | Script reviewer và bộ PR mẫu | Khó | W017-1 | Chờ |
| W017-3 | `review.yml`, tách job gọi model và job ghi kết quả | Khó | W017-2 | Chờ |
| W017-4 | Đo báo động giả | Owner + Dễ | W017-3 | Chờ |

### W017-2 · Script reviewer và bộ PR mẫu
- Đầu vào: SPEC trên `main` và diff của PR. Đầu ra mỗi AC: `{"ac_id":"AC1","verdict":"pass|fail|unclear","evidence":"src/a.ts:12"}`.
- Kiểm định dạng bằng `jq`; dòng dẫn chứng phải có trong diff. Sai định dạng thì ghi "reviewer không chạy được", không thử lại quá một lần.
- Bộ mẫu ít nhất sáu PR: ba đúng, ba có lỗi gieo sẵn.

### W017-3 · `review.yml`
- Không dùng `pull_request_target`. Chỉ chạy cho nhánh `ai/build-*` trong cùng repo, không chạy cho fork.
- Job gọi model có key nhưng không có quyền ghi GitHub. Job ghi kết quả có quyền ghi check và comment nhưng không có key.
- Kết quả là check không bắt buộc và **một** comment được cập nhật tại chỗ. Bật bằng biến `AI_REVIEW_ENABLED`.
- Quyền ghi check có thể cần thêm quyền cho App: Owner duyệt trước.

### W017-4 · Đo báo động giả
- Owner đánh dấu từng ý kiến đúng, sai hay không có ích trên số PR đã định trước. Kết quả dưới ngưỡng thì tắt.

## Verification
- Tests: bộ PR mẫu; test định dạng và prompt injection.

## Risk / rollback
- Risk: thêm một nơi giữ key; Owner tin reviewer quá mức.
- Rollback: `AI_REVIEW_ENABLED=false`, thu hồi key riêng.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
