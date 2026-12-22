# TASK-004 — Nâng kế hoạch lên v2.1

| Field | Value |
|---|---|
| ID | TASK-004 |
| Status | Done |
| Milestone | M0 |
| Risk | Low |
| Owner | Human: Quan Dao Minh / AI role: Planner |
| Priority | P0 |
| Dependencies | - |
| Wave / Parallel | 1 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Codex |
| AI / Model / Reasoning | ChatGPT / gpt-6.2-sol / Medium |
| Verification environment | Bash trên macOS |
| Reviewer | Owner |
| Issue / PR | [#3](https://github.com/quanvlg/agent-platform/pull/3), [#5](https://github.com/quanvlg/agent-platform/pull/5) |

## Goal
Loại bỏ mâu thuẫn trong kế hoạch và xác định bằng chứng cần có trước khi chạy model thật.

## Context / evidence
[Acceptance](../../scripts/ci/acceptance.sh#L26-L94) duyệt từ thư mục test. [Worker](../../bootstrap/product/AGENTS.md#L24-L28) bị cấm sửa SPEC. [Finalize](../../scripts/ai/finalize.sh#L42-L48) chưa có dữ liệu sau merge. Xem thêm TASK-002 và TASK-003.

## Scope
Cập nhật kế hoạch, phạm vi MVP, README và tiến độ. Giữ nguyên các thay đổi TASK-001 có sẵn. Không sửa runtime, chính sách hay CI.

## Acceptance criteria
- [x] AC1. Phân biệt rõ hiện trạng với yêu cầu v2.1 và quy định ai được đổi trạng thái SPEC.
- [x] AC2. Có điều kiện chặn cho test lỗi, khoá, ngân sách, cách ly và tiêu chí phục hồi.
- [x] AC3. Mỗi mốc có bằng chứng nghiệm thu. M5 có nhánh bỏ qua với lý do định lượng.

## Plan
1. Đối chiếu các quyết định v2 với code và task hiện tại.
2. Sửa tại nguồn, rà lại liên kết và đối chiếu các mốc với bảng tiến độ.

## Verification
Chạy `bash scripts/check-progress.sh`, `git diff --check`, kiểm tra liên kết Markdown và rà diff. Đối chiếu từng AC với kế hoạch.

## Risk / rollback
Nguy cơ nhầm yêu cầu thiết kế với tính năng đã triển khai. Giữ các mốc chưa xác minh ở trạng thái hiện tại. Khi cần, hoàn nguyên riêng thay đổi tài liệu TASK-004.

## Handoff
- Cập nhật `docs/DESIGN_v2.md`, `docs/PROJECT.md`, `README.md`, `PROGRESS.md` và task này. Giữ đường dẫn thiết kế để các tham chiếu cũ vẫn dùng được.
- AC1 đạt ở Luồng làm việc. AC2 đạt ở Khoá và vòng đời task, Cổng chất lượng và Vận hành và token. AC3 đạt ở Thứ tự triển khai và bảng milestone.
- macOS, 16/12/2026. Kiểm tra tiến độ đạt 4 task, diff và liên kết nội bộ đạt. Đã rà phạm vi, chỉ thay tài liệu.
- Không chạy lại test runtime hay CI vì thay đổi chỉ gồm Markdown. Chưa có môi trường GitHub để kiểm chứng M1–M2.
- 2026-12-22, Claude Code: thêm ADR-006 và ADR-007, sửa DESIGN_v2, DOMAIN, TEST_STRATEGY, DELIVERY_PLAN và trang review cho khớp; thêm `docs/RUNBOOK.md`. Chỉ đổi tài liệu.
- 2026-12-22, công cụ và tinh gọn: thêm skill `check`, `scripts/check.sh`, `docs/RECOMMENDED.md`; tắt ba plugin nặng trong `.claude/settings.json`; bỏ `docs/SETUP_GUIDE.md` (trùng README) và `templates/TEST_PLAN.md` (trùng mục Verification của task). Script có thử ca lỗi gieo sẵn: báo FAIL và thoát mã 1.
- Tests run + results: 2026-12-22, macOS. `bash scripts/check.sh` đạt (tiến độ, khoảng trắng, 56 test Bats); liên kết nội bộ không hỏng; Mermaid trong DELIVERY_PLAN và ARCHITECTURE đọc được. Lint chạy trong CI.
- 2026-12-22, review do Claude Code (`claude-opus-5-6`) làm. Không độc lập hoàn toàn vì cùng phiên đã sửa một phần tài liệu; Owner duyệt cuối. Phát hiện và đã sửa: thiếu quy định nơi chạy test của Boss (nay chỉ ở `verify`), ADR-003 và ADR-004 còn ghi chờ duyệt, số liệu cũ.
- Owner duyệt ADR-003, ADR-004, ADR-007 và chuyển Done ngày 2026-12-22. Ngưỡng của đợt thử 10 issue sẽ duyệt trước khi bắt đầu TASK-012. Tiếp theo: TASK-002.
