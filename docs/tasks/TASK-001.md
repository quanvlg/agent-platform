# TASK-001: Bootstrap: điền các mục [TBD] của dự án

| Field | Value |
|---|---|
| ID | TASK-001 |
| Status | Ready |
| Milestone | M0 |
| Risk | Low |
| Owner | Human: [TBD] / AI role: Planner |
| Issue / PR | [TBD] |

## Goal
Biến repo mẫu thành repo của một dự án cụ thể: chốt scope, stack, lệnh và ràng buộc bảo mật, để task code đầu tiên có đủ ngữ cảnh đã được xác minh.

## Context / evidence
- Current behavior: mọi thông số của dự án đều đang là `[TBD]`.
- Relevant files/modules (verified): `docs/PROJECT.md`, `docs/ARCHITECTURE.md`, `docs/SECURITY.md`, `docs/DOMAIN.md`, `CLAUDE.md` §2, `.github/workflows/ci.yml`.

## Scope
### In scope
- [ ] Điền thông tin dự án, scope In/Out và MVP.
- [ ] Chốt stack và ghi ADR-001.
- [ ] Phân loại dữ liệu và xác định compliance.

### Out of scope
- [ ] Viết code tính năng.

## Acceptance criteria
- [ ] `docs/PROJECT.md`: Identity, Scope In/Out, MVP không còn `[TBD]`.
- [ ] `docs/ARCHITECTURE.md`: có stack, ADR-001 được Owner duyệt.
- [ ] `docs/SECURITY.md`: đã điền Scope and classification.
- [ ] `CLAUDE.md` §2: lệnh nào áp dụng thì đã điền và đã xác minh; lệnh nào không áp dụng thì ghi `N/A`.
- [ ] `.github/workflows/ci.yml`: job `quality` chạy lệnh thật, không còn placeholder.
- [ ] Đã tạo `TASK-002` cho workflow đầu tiên (M1/M2).
- [ ] Mục `[TBD]` nào còn lại thì có lý do và có owner.

## Constraints
- Security/data: không ghi secret thật vào tài liệu.
- Do not change: `docs/SECURITY.md` §0 nếu Owner chưa duyệt.

## Plan
1. [ ] Owner trả lời các câu hỏi Open questions trong `docs/PROJECT.md`.
2. [ ] AI điền tài liệu theo câu trả lời, ghi rõ `Assumption` ở chỗ nào là giả định.
3. [ ] Owner review và duyệt.

## Verification
- Tests to add/update: không có.
- Commands: `bash scripts/check-progress.sh`; `grep -rn "\[TBD" --include="*.md" .` để rà các mục còn lại.
- Manual/integration checks: Owner đọc lại và duyệt.

## Risk / rollback
- Risk: điền đoán khiến các task sau dựa trên thông tin sai.
- Mitigation: chỉ điền thông tin đã được Owner xác nhận.
- Rollback: revert PR.

## Handoff
- Changed files:
- Tests run + results:
- Not tested + reason:
- Assumptions / [TBD] còn mở:
- Remaining risks:
- Next action:
- Human decision required:
