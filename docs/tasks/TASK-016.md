# TASK-016 — Issue cỡ M

| Field | Value |
|---|---|
| ID | TASK-016 |
| Status | Not Started |
| Priority | P2 |
| Dependencies | TASK-015 |
| Wave / Parallel | 11 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M6 |
| Risk | Medium |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Nhận được issue cỡ M: tối đa 15 file, 400 dòng, 7 AC, ba module, mà chất lượng không giảm so với cỡ S.

## Context / evidence
- Chỉ làm khi TASK-015 chọn. Giới hạn cỡ M: [DESIGN_v2](../DESIGN_v2.md#phạm-vi-và-chất-lượng-code).

## Acceptance criteria
- [ ] AC1 (F-06): Một đợt issue M đạt ngưỡng Owner duyệt trước; không run nào vượt TTL.
- [ ] AC2: Hành vi cỡ S không đổi; tắt cỡ M thì trở lại đúng bản MVP.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W016-1 | Cho phép `size: M` ở mọi điểm kiểm | Vừa | TASK-015 | Chờ |
| W016-2 | Đo thời gian, chỉnh timeout và TTL | Vừa | W016-1 | Chờ |
| W016-3 | Đợt thử issue M | Owner + Dễ | W016-2 | Chờ |

### W016-1 · Cho phép `size: M` ở mọi điểm kiểm
- **Sửa:** `check_patch.sh`, `prepare_build.sh`, `prompts/boss.md`, `ai/models.json` và test.
- Bật bằng biến repo `AI_ALLOW_M=true`; mặc định tắt. Boss đề xuất cỡ, Owner xác nhận khi duyệt SPEC; Worker dùng model mạnh hơn cho M.
- Test: tại ngưỡng và quá ngưỡng một đơn vị; biến tắt thì M bị từ chối.

### W016-2 · Đo thời gian, chỉnh timeout và TTL
- Chạy hai issue M, ghi thời gian từng job. Chỉnh `timeout-minutes` theo số đo rồi sửa TTL; `ttl.bats` phải xanh.

### W016-3 · Đợt thử issue M
- Quy trình như W012-3; so tỷ lệ sửa tay và xanh vòng đầu với cỡ S.

## Verification
- Tests: `tests/ai/{check_patch,prepare_build,ttl}.bats`.

## Risk / rollback
- Risk: PR lớn khó review kỹ.
- Rollback: `AI_ALLOW_M=false`.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
