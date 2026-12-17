# PROGRESS — Human & AI Project Dashboard

> File này là dashboard gọn: mỗi task một dòng. Chi tiết và phần handoff nằm trong `docs/tasks/TASK-NNN.md`. Quy tắc cập nhật xem `docs/tasks/README.md`. `bash scripts/check-progress.sh` kiểm tra bảng này có khớp với các task file hay không.

## 1. Project status

| Field | Value |
|---|---|
| Project | agent-platform |
| Overall status | Build. Mã GĐ1–GĐ2 xong, chờ cài đặt trên GitHub |
| Current milestone | M1 |
| Updated at | 2026-12-13 |
| Human Owner | Quan Dao Minh |

## 2. Milestones

M1–M6 ứng với 6 giai đoạn của `docs/DESIGN_v2.md` "Thứ tự triển khai". Không sang milestone sau khi milestone trước chưa có bằng chứng.

| ID | Outcome | Status | Acceptance evidence | Owner |
|---|---|---|---|---|
| M0 | Chốt scope, rủi ro, stack và AC đầu tiên | In Progress | TASK-001 Done | Human |
| M1 | GĐ1 Nền: `ci-gate` bắt buộc, ruleset, template repo sản phẩm | Blocked | TASK-002: 5 PR thử ra đúng kết quả | Human/AI |
| M2 | GĐ2 Khoá và vận hành: khoá ref, janitor, `AI_ENABLED`, sổ cái (job giả) | Blocked | TASK-003: 8 kịch bản GĐ2 đúng | Human/AI |
| M3 | GĐ3 `ai:plan`: Boss, spec critic, PR spec | Not Started | Owner duyệt 3–5 SPEC thật | Human/AI |
| M4 | GĐ4 `ai:build` cho `size:S` | Not Started | 10 task `size:S` thật; có mốc trong sổ cái | Human/AI |
| M5 | GĐ5 `run_checks` | Not Started | Chỉ bật khi tỷ lệ xanh vòng đầu < ~60% | Human/AI |
| M6 | GĐ6 `review.yml`, mutation testing, `size:M` | Not Started | Check tư vấn chạy; ngưỡng mutation đã chốt | Human/AI |

Status hợp lệ: `Not Started`, `Ready`, `In Progress`, `Blocked`, `In Review`, `Done`.

## 3. Tasks

Mỗi agent chỉ sửa dòng của task mình đang làm. Cột Status phải khớp với task file.

| ID | Task | Milestone | Risk | Owner | Status | Branch / PR |
|---|---|---|---|---|---|---|
| TASK-001 | Bootstrap: điền các mục [TBD] của dự án | M0 | Low | Human + AI | In Progress | - (chưa commit) |
| TASK-002 | GĐ1 Nền: CI bắt buộc, ruleset, template repo sản phẩm | M1 | Medium | Human + AI | Blocked | - (chưa commit) |
| TASK-003 | GĐ2 Khoá và vận hành: khoá ref, gate, finalize, janitor, sổ cái | M2 | High | Human + AI | Blocked | - (chưa commit) |

## 4. Decisions (scope / process)

Quyết định kiến trúc ghi bằng ADR trong `docs/ARCHITECTURE.md`. Bảng này chỉ ghi quyết định về scope, ưu tiên và quy trình.

| Date | Decision | Reason | Approved by |
|---|---|---|---|
| 2026-12-07 | Thiết kế v2 (`docs/DESIGN_v2.md`): 3 workflow, 3 vùng tin cậy, GitHub Free, repo public | Rà soát vận hành | Owner |
| 2026-12-08 | Triển khai theo 6 giai đoạn; platform tách repo riêng; repo sản phẩm là monorepo TS + Python | Phương án triển khai (plan mode) | Owner |
| 2026-12-13 | Repo theo engineering-template: task file + `PROGRESS.md`; mỗi giai đoạn là một milestone | Chuẩn hoá quy trình cho người và agent | Owner (yêu cầu chuẩn hoá) |
| 2026-12-13 | Kích thước PR của repo này theo `QUALITY_GATES.md` §3 (~400 dòng). Lần đầu đưa GĐ1–GĐ2 lên sẽ vượt ngưỡng: tách thành 3 PR theo TASK-001/002/003 | Dễ review | [TBD - Owner] |

## 5. Risks & blockers

| ID | Risk / Blocker | Impact | Mitigation / Next action | Owner |
|---|---|---|---|---|
| B-01 | Chưa có repo GitHub, GitHub App, environment, biến repo, nhánh `ledger` | TASK-002, TASK-003 không kiểm chứng được trên GitHub | Owner làm `README.md` "Cài đặt" GĐ1 và GĐ2 | Owner |
| R-01 | Ruleset repo sản phẩm bắt buộc code owner duyệt, nên PR do Owner tự mở không merge được | Owner không tự sửa tay được trên repo sản phẩm | Owner chọn: giữ nguyên, hoặc thêm Owner làm bypass actor | Owner |
| R-02 | Ba giả định về hành vi GitHub chưa kiểm (`docs/ARCHITECTURE.md` "Open questions") | Khoá hoặc secret không hoạt động như thiết kế | Kiểm đầu tiên khi cài đặt GĐ2; có phương án dự phòng `LOCK_REF` | AI + Owner |
| R-03 | TASK-003 (High) chưa có review độc lập và bug hunt | Lỗi logic khoá lọt qua | `/review-task TASK-003` + bug hunt trước khi đặt In Review | AI + Owner |
