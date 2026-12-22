# TASK-001: Bootstrap: điền các mục [TBD] của dự án

| Field | Value |
|---|---|
| ID | TASK-001 |
| Status | Done |
| Milestone | M0 |
| Risk | Low |
| Owner | Human: Quan Dao Minh / AI role: Planner |
| Issue / PR | Bản đầu: [#1](https://github.com/quanvlg/agent-platform/pull/1). Phần còn lại: [#3](https://github.com/quanvlg/agent-platform/pull/3) |
| Priority | P0 |
| Dependencies | - |
| Wave / Parallel | 1 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Codex |
| AI / Model / Reasoning | ChatGPT / gpt-6.2-sol / Medium |
| Verification environment | Bash trên macOS |
| Reviewer | Owner |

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
- [x] `docs/PROJECT.md` có Identity, Scope In/Out và MVP. Owner xác nhận `quanvlg` ngày 2026-12-16.
- [x] `docs/ARCHITECTURE.md`: có stack, ADR-001 được Owner duyệt. (ADR-001 được duyệt ngày 2026-12-08 theo bảng Architecture decisions. ADR-003 phần chi tiết và ADR-004 được duyệt ngày 2026-12-22.)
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

### Đóng task ngày 2026-12-22

Owner duyệt ADR-003, ADR-004 và chuyển task sang Done. Còn mở, đều chờ Owner: URL kiểm tra OmniRoute (cần cho TASK-003), điều khoản dùng model và dữ liệu cá nhân (`docs/SECURITY.md`, cần trước TASK-009).

### Rà tiến độ và môi trường ngày 2026-12-17

- Sửa thông tin đã cũ về remote trong `PROGRESS.md` B-01, `docs/DELIVERY_PLAN.md` §4–5 và trường Issue / PR của TASK-001, 002, 003. Không đổi trạng thái, AC hay phân công.
- macOS: Bats 50/50, ShellCheck đạt, actionlint 1.7.12 qua Docker đạt, kiểm tra tiến độ 8 task đạt. Kết quả vẫn dùng `gh` giả.
- Trên GitHub: `main` là `095219d`, CI đỏ ở job mẫu "Not configured". Chưa có ruleset, environment hay biến.
- Owner đã chốt: repo thử, bypass (R-01), model và reasoning, không đặt trần tiền và ưu tiên tiết kiệm token. Đã cập nhật DESIGN_v2, PROJECT, DOMAIN, TEST_STRATEGY, SECURITY, DELIVERY_PLAN và TASK-008.
- Chờ Owner: duyệt ADR-003, ADR-004 và merge các PR.

### Đồng bộ ngày 2026-12-16

- Owner xác nhận tài khoản GitHub và cho phép cập nhật mô tả cùng lệnh trong `CLAUDE.md`. Giữ nguyên chính sách, CI và mã thực thi.
- Đã chạy `bash ../project-md-template/engineering-template/scripts/setup.sh "$PWD" --existing --no-git --yes` sau khi xem trước. Bản mẫu `3263600` có 30 file trùng tên, 19 file giống hệt. Đã chuyển các bản đối chiếu ra thư mục tạm.
- Cập nhật `README.md`, `CLAUDE.md`, `PROGRESS.md`, các tài liệu `SETUP_GUIDE`, `PROJECT`, `ARCHITECTURE`, `DOMAIN`, `TEST_STRATEGY` trong `docs/` và task này. Đạt AC Identity và xác minh lại ADR-001. Các mục còn chờ duyệt nằm ngoài AC của ADR-001.
- macOS đạt ShellCheck theo `CLAUDE.md` §2, `bash scripts/check-progress.sh` (3 task), `git diff --check` và kiểm tra liên kết nội bộ. npx offline báo `ENOTCACHED`, nên dùng trực tiếp Bats 1.13.0 có trong cache npm. `LC_ALL=C bats --recursive tests/` đạt 50/50, lọc `-f "acquire khi trống"` đạt 1/1.
- Chưa chạy lại actionlint và zizmor vì thiếu trong PATH. Chưa kiểm thử GitHub vì chưa cấu hình remote. Kết quả local dùng API giả.
- Chờ Owner review, chốt repo thử, R-01, hạn mức, URL kiểm tra OmniRoute và các quyết định còn mở trong [PROJECT](../PROJECT.md), [DOMAIN](../DOMAIN.md), [SECURITY](../SECURITY.md), ADR-003 và ADR-004. Chưa mở PR.

### Bàn giao ban đầu ngày 2026-12-13
- Changed files: `README.md` (gộp `README-org.md`, bỏ tham chiếu `scripts/setup.sh` không có trong repo), `CLAUDE.md` §2, `PROGRESS.md`, `docs/PROJECT.md`, `docs/ARCHITECTURE.md`, `docs/DOMAIN.md`, `docs/SECURITY.md` (giữ nguyên §0), `docs/TEST_STRATEGY.md` §5 §7, `docs/tasks/TASK-002.md` và `TASK-003.md` (mới), `bootstrap/product/spec/_TEMPLATE.md` (theo `templates/SPEC.md`). Đổi chỗ: `AI_Software_OS_ke_hoach_v2.md` → `docs/DESIGN_v2.md`; `templates/{product,platform}` → `bootstrap/`; `ci-org.yml` → `product-ci.yml`; `self-ci.yml` gộp vào `ci.yml`.
- Tests run + results: `bash scripts/check-progress.sh`, macOS, 2026-12-13.
- Not tested + reason: CI trên GitHub chưa chạy, vì repo chưa được push.
- Assumptions / [TBD] còn mở: hạn mức chi OmniRoute; `OMNIROUTE_HEALTH_URL`; quyết định ruleset (R-01); điều khoản dùng model (`docs/SECURITY.md`). Tất cả do Owner trả lời.
- Remaining risks: tài liệu kiến trúc mô tả hệ chưa chạy thật; các chỗ chưa kiểm đều ghi `Assumption`.
- Next action: Owner trả lời Open questions, duyệt ADR-003 (chi tiết) và ADR-004.
- Human decision required: các mục ở `docs/PROJECT.md` "Open questions"; R-01.
