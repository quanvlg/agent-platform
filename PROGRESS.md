# PROGRESS — Human & AI Project Dashboard

> File này là dashboard gọn: mỗi task một dòng. Chi tiết và phần handoff nằm trong `docs/tasks/TASK-NNN.md`. Quy tắc cập nhật xem `docs/tasks/README.md`. `bash scripts/check-progress.sh` kiểm tra bảng này có khớp với các task file hay không.

## 1. Project status

| Field | Value |
|---|---|
| Project | agent-platform |
| Overall status | Discovery |
| Current milestone | M0 |
| Updated at | [TBD] |
| Human Owner | [TBD] |

## 2. Milestones

| ID | Outcome | Status | Acceptance evidence | Owner |
|---|---|---|---|---|
| M0 | Chốt scope, rủi ro, stack và AC đầu tiên | Not Started | TASK-001 Done | Human |
| M1 | Nền tảng tối thiểu chạy được | Not Started | Setup tái lập được + CI `quality` xanh | Human/AI |
| M2 | Workflow end-to-end đầu tiên | Not Started | Test + demo workflow | Human/AI |
| M3 | Các tích hợp bắt buộc | Not Started | Bằng chứng tích hợp | Human/AI |
| M4 | Sẵn sàng release | Not Started | `QUALITY_GATES.md` §5 | Human |

Status hợp lệ: `Not Started`, `Ready`, `In Progress`, `Blocked`, `In Review`, `Done`.

## 3. Tasks

Mỗi agent chỉ sửa dòng của task mình đang làm. Cột Status phải khớp với task file.

| ID | Task | Milestone | Risk | Owner | Status | Branch / PR |
|---|---|---|---|---|---|---|
| TASK-001 | Bootstrap: điền các mục [TBD] của dự án | M0 | Low | Human + AI | Ready | - |

## 4. Decisions (scope / process)

Quyết định kiến trúc ghi bằng ADR trong `docs/ARCHITECTURE.md`. Bảng này chỉ ghi quyết định về scope, ưu tiên và quy trình.

| Date | Decision | Reason | Approved by |
|---|---|---|---|
| [TBD] | [TBD] | [TBD] | [TBD] |

## 5. Risks & blockers

| ID | Risk / Blocker | Impact | Mitigation / Next action | Owner |
|---|---|---|---|---|
| [TBD] | [TBD] | [TBD] | [TBD] | [TBD] |
