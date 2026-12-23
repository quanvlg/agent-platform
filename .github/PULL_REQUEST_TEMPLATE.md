## Loại PR của agent-platform

- [ ] Nhánh công việc → `testing`. Worker kiểm tra review, Handoff và CI trước khi tự merge.
- [ ] `testing` → `main`. Thay phần dưới bằng báo cáo `templates/MAIN_PR_REPORT.md` đã duyệt, gồm hai SHA, bằng chứng duyệt, agent được giao và PR thành phần.
- [ ] Đồng bộ `main` → `testing` sau khi đối chiếu lịch sử theo RUNBOOK §1. Ghi PR liên quan, SHA và CI.

## Task
- Task: `docs/tasks/TASK-NNN.md` / Issue: #
- Risk level: Low / Medium / High (`QUALITY_GATES.md` §2)

## Goal
[Kết quả của PR này, và vì sao cần nó.]

## Scope
- In:
- Out:

## Changes
- [Thay đổi và ảnh hưởng]

## Acceptance criteria
- [ ] AC1
- [ ] AC2

## Verification
- [ ] Đã thêm hoặc cập nhật test (bug: test đã đỏ trước khi sửa)
- [ ] Lint / typecheck / build (nếu áp dụng)
- [ ] Đã kiểm chứng integration hoặc chạy thử thực tế (nếu áp dụng)
- [ ] Không xóa, skip hay nới test nào (`QUALITY_GATES.md` §4)

Lệnh đã chạy và kết quả thực tế:
```text
[paste output]
```

## Risk and operations
- Data migration:
- Security impact:
- Deployment / rollback:
- Known limitations:

## Checklist
- [ ] PR ≤ ~400 dòng diff, hoặc đã giải thích lý do (`QUALITY_GATES.md` §3)
- [ ] Không có thay đổi ngoài scope, không có dead code hay debug artifact
- [ ] Đã cập nhật tài liệu bị ảnh hưởng
- [ ] Đã cập nhật task file + `PROGRESS.md`, và `scripts/check-progress.sh` pass

## Review và quyết định
- Review theo mức rủi ro, phê duyệt cần Human và liên kết bằng chứng
- Kết quả kiểm tra sau merge, SHA và việc còn lại (cập nhật trong PR)
