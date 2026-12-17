# TASK-001: Bootstrap: điền các mục [TBD] của dự án

| Field | Value |
|---|---|
| ID | TASK-001 |
| Status | In Progress |
| Milestone | M0 |
| Risk | Low |
| Owner | Human: Quan Dao Minh / AI role: Planner |
| Issue / PR | [TBD] |

## Goal
Biến repo mẫu thành repo của một dự án cụ thể: chốt scope, stack, lệnh và ràng buộc bảo mật, để task code đầu tiên có đủ ngữ cảnh đã được xác minh.

## Context / evidence
- Current behavior (trước task): mọi thông số của dự án đều là `[TBD]`; repo vừa được khởi tạo từ engineering-template (commit `095219d`), cạnh mã GĐ1 viết trước đó.
- Related docs / SPEC: `docs/DESIGN_v2.md`; phương án 6 giai đoạn Owner duyệt ngày 2026-12-08.
- Relevant files/modules (verified): `docs/PROJECT.md`, `docs/ARCHITECTURE.md`, `docs/SECURITY.md`, `docs/DOMAIN.md`, `CLAUDE.md` §2, `.github/workflows/ci.yml`.

## Scope
### In scope
- [x] Điền thông tin dự án, scope In/Out và MVP.
- [x] Chốt stack và ghi ADR-001.
- [x] Phân loại dữ liệu và xác định compliance.
- [x] Chuẩn hoá file có sẵn theo cấu trúc template: gộp README, tách CI của repo này (`ci.yml`) khỏi CI dùng chung (`product-ci.yml`), chuyển template repo sản phẩm sang `bootstrap/`.

### Out of scope
- [ ] Viết code tính năng.

## Acceptance criteria
- [ ] `docs/PROJECT.md`: Identity, Scope In/Out, MVP không còn `[TBD]`. (Scope, MVP xong; Identity còn GitHub handle của Owner.)
- [ ] `docs/ARCHITECTURE.md`: có stack, ADR-001 được Owner duyệt. (Đã có stack và ADR-001..005; ADR-003 phần chi tiết và ADR-004 chờ Owner duyệt.)
- [x] `docs/SECURITY.md`: đã điền Scope and classification.
- [x] `CLAUDE.md` §2: lệnh nào áp dụng thì đã điền và đã xác minh; lệnh nào không áp dụng thì ghi `N/A`.
- [x] `.github/workflows/ci.yml`: job `quality` chạy lệnh thật, không còn placeholder.
- [x] Đã tạo `TASK-002` cho workflow đầu tiên (M1/M2).
- [x] Mục `[TBD]` nào còn lại thì có lý do và có owner.

## Constraints
- Security/data: không ghi secret thật vào tài liệu.
- Do not change: `docs/SECURITY.md` §0 nếu Owner chưa duyệt.

## Plan
1. [ ] Owner trả lời các câu hỏi Open questions trong `docs/PROJECT.md`.
2. [x] AI điền tài liệu theo `DESIGN_v2.md` và các quyết định đã duyệt, ghi rõ `Assumption` ở chỗ nào là giả định.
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
- Changed files: `README.md` (gộp `README-org.md`, bỏ tham chiếu `scripts/setup.sh` không có trong repo), `CLAUDE.md` §2, `PROGRESS.md`, `docs/PROJECT.md`, `docs/ARCHITECTURE.md`, `docs/DOMAIN.md`, `docs/SECURITY.md` (giữ nguyên §0), `docs/TEST_STRATEGY.md` §5 §7, `docs/tasks/TASK-002.md` và `TASK-003.md` (mới), `bootstrap/product/spec/_TEMPLATE.md` (theo `templates/SPEC.md`). Đổi chỗ: `AI_Software_OS_ke_hoach_v2.md` → `docs/DESIGN_v2.md`; `templates/{product,platform}` → `bootstrap/`; `ci-org.yml` → `product-ci.yml`; `self-ci.yml` gộp vào `ci.yml`.
- Tests run + results: `bash scripts/check-progress.sh`, macOS, 2026-12-13 (kết quả ở `PROGRESS.md` §4).
- Not tested + reason: CI trên GitHub chưa chạy, vì repo chưa được push.
- Assumptions / [TBD] còn mở: GitHub handle của Owner; hạn mức chi OmniRoute; `OMNIROUTE_HEALTH_URL`; quyết định ruleset (R-01); điều khoản dùng model (`docs/SECURITY.md`). Tất cả do Owner trả lời.
- Remaining risks: tài liệu kiến trúc mô tả hệ chưa chạy thật; các chỗ chưa kiểm đều ghi `Assumption`.
- Next action: Owner trả lời Open questions, duyệt ADR-003 (chi tiết) và ADR-004.
- Human decision required: các mục ở `docs/PROJECT.md` "Open questions"; R-01.
