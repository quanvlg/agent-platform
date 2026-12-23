# TASK-012 — Đánh giá MVP bằng 10 issue

| Field | Value |
|---|---|
| ID | TASK-012 |
| Status | In Progress |
| Priority | P1 |
| Dependencies | TASK-011 |
| Wave / Parallel | 9 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / Medium |
| Verification environment | macOS và GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M4 |
| Risk | Medium |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Có số liệu từ 10 issue thật để Owner quyết định dùng tiếp, sửa hay dừng, và để chọn phần nào của bản Full đáng làm.

## Context / evidence
- Chỉ số và cách tính: [DESIGN_v2 "Đối soát và đo lường"](../DESIGN_v2.md#đối-soát-và-đo-lường).

## Scope
### In scope
- [ ] Script tính chỉ số, chạy 10 issue, báo cáo, quyết định.
### Out of scope
- [ ] Sửa prompt hoặc model giữa đợt; làm tính năng Full.

## Acceptance criteria
- [ ] AC1 (AC-08): Báo cáo có đủ bảy chỉ số với tử số và mẫu số, gồm cả issue thất bại; thiếu dữ liệu thì ghi thiếu.
- [ ] AC2 (AC-08): `reconcile.sh` không còn dòng thiếu cho đợt thử.
- [ ] AC3 (AC-08): Owner ghi quyết định vào `PROGRESS.md`; chỉ số revert chốt khi đủ 14 ngày sau lần merge cuối.

## Constraints
- Security/data: báo cáo công khai, chỉ có số liệu.
- Compatibility: đọc được mọi dòng sổ cái cũ.
- Do not change: ngưỡng đã duyệt, sau khi đợt thử bắt đầu.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W012-1 | `report.sh`: tính chỉ số | Vừa | TASK-011 | Đang làm · #44 (testing). Còn: vào `main`, đối chiếu với dòng build thật |
| W012-2 | Chốt ngưỡng và danh sách issue | Owner | TASK-011 | Chờ |
| W012-3 | Chạy 10 issue | Owner + Dễ | W012-1, W012-2 | Chờ |
| W012-4 | Báo cáo và quyết định | Vừa + Owner | W012-3 | Chờ |

Trạng thái đối chiếu với git và PR ngày 2026-12-23. "main" và "testing" là nhánh đã chứa PR; `testing` chưa vào `main`.

### W012-1 · `report.sh`: tính chỉ số

- **Nhánh:** `feat/TASK-012-w1-report`
- **Được sửa:** file mới `scripts/ai/report.sh`, `tests/ai/report_metrics.bats`

1. Đầu vào: file sổ cái, và một CSV Owner điền: `issue,minutes_owner,minutes_self,manual_edit,merged,merged_at,reverted`.
2. In bảng Markdown đúng bảy chỉ số của DESIGN. Mỗi dòng có tử số, mẫu số, giá trị, ngưỡng và Đạt, Không đạt hoặc Chưa đủ dữ liệu.
3. Đếm theo issue; token cộng mọi lần chạy, kể cả thất bại. Có `null` thì ghi "thiếu N dòng", không coi là 0.
4. Test: mẫu số 0; issue chạy hai lần; token thiếu; PR chưa đủ 14 ngày.

### W012-2 · Chốt ngưỡng và danh sách issue

Owner duyệt bảng ngưỡng trong DESIGN và chọn 10 issue cỡ S liên tiếp, đủ điều kiện, **trước** khi chạy. Ghi danh sách và SHA `main` lúc bắt đầu vào Báo cáo.

### W012-3 · Chạy 10 issue

- **Dùng repo thử.** Không đổi prompt, model hay platform giữa đợt; bắt buộc phải đổi thì bắt đầu lại đợt mới.
- Người vận hành ghi CSV sau mỗi issue, chạy `reconcile.sh` cuối mỗi tuần.

**Dừng đợt** khi có sự cố an toàn: lộ khoá, ghi ngoài phạm vi, hoặc hai run chồng nhau.

### W012-4 · Báo cáo và quyết định

1. Chạy `reconcile.sh` cho từng tháng và bổ sung dòng thiếu bằng `ledger.sh`, vì `report.sh` không biết dòng nào bị mất. Rồi chạy `report.sh`, ghi `docs/reports/mvp-10-issues.md`: bảng chỉ số, nguyên nhân từng thất bại, nhận xét.
2. Phân loại nguyên nhân không xanh vòng đầu: SPEC, code, hạ tầng, model. TASK-015 dùng bảng này.
3. Owner chọn tiếp tục, sửa rồi đo lại, hoặc dừng. Khi đủ 14 ngày thì cập nhật chỉ số revert rồi mới đặt task `Done`.

## Verification
- Tests: `tests/ai/report_metrics.bats`.
- Commands: `CLAUDE.md` §2.
- Manual: Owner tính tay lại hai chỉ số để đối chiếu.

## Risk / rollback
- Risk: 10 issue là mẫu nhỏ, dễ kết luận quá mức.
- Mitigation: chỉ quyết định bước kế tiếp, không coi là chứng minh chất lượng lâu dài.
- Rollback: `AI_ENABLED=false`; CI và ruleset vẫn dùng bình thường.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
- Báo cáo W012-1 (2026-12-22, phiên Claude Code; Supervisor claude-opus-5-6 review và chạy lại test 21/21): `report.sh <sổ-cái.jsonl>... <owner.csv>` in bảy chỉ số.
  - Tổng issue là hợp của CSV và sổ cái, nên phải lọc trước những issue ngoài đợt thử.
  - "Xanh vòng đầu" là lần build đầu tiên thành công với `rounds` 1 (đổi ở W011-3, trước đó suy từ `usage[].round`); build thành công mà `rounds` là 0 hoặc null thì ghi thiếu dữ liệu; lần đầu lỗi hạ tầng cũng tính là không xanh. Cần đối chiếu lại khi có dòng build thật.
  - Token mỗi PR và revert luôn ghi "Chưa đủ dữ liệu": đợt đầu chưa có mốc so sánh, và DESIGN không đặt ngưỡng revert.
  - Phải chạy `reconcile.sh` trước khi lập báo cáo: lần chạy lại lẻ mà thất bại ghi 0 token, và `report.sh` không phân biệt được với dòng của attempt trước bị mất.
