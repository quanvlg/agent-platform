# TASK-008 — Đo token và đối soát

| Field | Value |
|---|---|
| ID | TASK-008 |
| Status | Not Started |
| Priority | P0 |
| Dependencies | TASK-007 |
| Wave / Parallel | 6 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M2.5 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo, Draft trong DELIVERY_PLAN |

## Goal
Ghi đủ token từng lần gọi, dừng sạch khi gói thuê bao hết lượt và đối soát run cùng ledger. Không đặt trần tiền.

## Context / evidence
- AC: AC-05 trong [PROJECT](../PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21).
- Scope và bằng chứng: [DELIVERY_PLAN](../DELIVERY_PLAN.md#2-feature-breakdown), [TEST_STRATEGY](../TEST_STRATEGY.md#3-test-design), [DESIGN_v2](../DESIGN_v2.md).
- Tiền nhiệm: TASK-007. Chưa Ready khi tiền nhiệm chưa Done.

## Scope
### In scope
- [ ] Chỉ hành vi cần cho AC-05, kèm test tái hiện.
### Out of scope
- [ ] Tích hợp model thật và thay đổi ngoài AC-05.

## Acceptance criteria
- [ ] AC-05: đạt đúng bằng chứng ở DELIVERY_PLAN §7 trên cả môi trường được liệt kê.
- [ ] Lỗi không thuộc phạm vi được ghi lại, không nới test hoặc điều kiện bảo vệ.

## Constraints
- Security/data: tuân thủ SECURITY §0 và kế hoạch; dùng giả lập trước tài nguyên thật.
- Compatibility: Bash 3.2 và Ubuntu 24.04 khi áp dụng.
- Do not change: quy tắc bảo mật hoặc CI ngoài scope.

## Plan
1. Chờ tiền nhiệm và Owner duyệt kế hoạch theo mức Risk.
2. Viết test tái hiện, triển khai tối thiểu, review độc lập nếu High.

## Verification
- Tests: theo DELIVERY_PLAN §7.
- Commands: theo CLAUDE §2.
- Manual: chỉ dùng repo thử sau khi Owner phê duyệt.

## Risk / rollback
- Risk: thao tác đồng thời hoặc sai phân loại kết quả gây trạng thái/token sai.
- Mitigation: test biên và đối soát độc lập.
- Rollback: tắt AI, khôi phục bản trước theo ARCHITECTURE.

## Handoff
- Chưa bắt đầu. Draft, điều kiện Ready và prompt nằm trong DELIVERY_PLAN §3, §6–8.
