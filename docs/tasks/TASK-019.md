# TASK-019 — run_checks cho Worker

| Field | Value |
|---|---|
| ID | TASK-019 |
| Status | Not Started |
| Priority | P2 |
| Dependencies | TASK-018 |
| Wave / Parallel | 14 / No |
| Execution environment | Máy hiện tại / macOS |
| Agent | Claude Code hoặc Codex |
| AI / Model / Reasoning | TBD / Theo §5 / High |
| Verification environment | GitHub Actions ubuntu-24.04 |
| Reviewer | Reviewer độc lập và Owner |
| Milestone | M5 |
| Risk | High |
| Owner | Human: Quan Dao Minh / AI role: Implementer |
| Issue / PR | Chưa tạo |

## Goal
Worker được yêu cầu chạy kiểm tra trong lúc viết, để ít phải dùng vòng hai, mà code vẫn không chạy trên máy có key model.

## Context / evidence
- Chỉ làm khi TASK-015 chọn. Đây là phần rủi ro nhất của bản Full nên làm sau cùng. Yêu cầu: [DESIGN_v2 `run_checks`](../DESIGN_v2.md#run_checks-vòng-phản-hồi-nhanh-của-worker).

## Acceptance criteria
- [ ] AC1 (F-02): Code thử không đọc được secret, không ra mạng, không ghi được GitHub; lần gọi thứ tư trong một vòng bị từ chối.
- [ ] AC2 (F-03): Trên cùng bộ issue, tỷ lệ xanh vòng đầu tăng và token mỗi PR không tăng.
- [ ] AC3: Tắt `run_checks` thì hệ thống trở lại đúng bản MVP.

## Gói việc

| Gói | Việc | Mức | Cần xong trước | Trạng thái |
|---|---|---|---|---|
| W019-1 | So sánh cách cách ly và chọn | Khó | TASK-015 | Chờ |
| W019-2 | Bản thử cách ly, chưa nối model | Khó | W019-1, Owner duyệt | Chờ |
| W019-3 | Nối thành công cụ của Worker | Khó | W019-2 | Chờ |
| W019-4 | Đo trên cùng bộ issue | Owner + Dễ | W019-3 | Chờ |

### W019-1 · So sánh cách cách ly và chọn
- So ít nhất hai cách: chạy trong container không mạng trên cùng runner; gửi patch sang một job hoặc workflow khác rồi đợi kết quả. Tiêu chí: key có nằm cùng máy không, có thoát ra được không, độ trễ, độ phức tạp.
- Container cùng runner vẫn chung máy với key, tức yếu hơn quy tắc hiện tại. Nếu chọn cách này phải có ADR và Owner chấp nhận rõ ràng.

### W019-2 · Bản thử cách ly
- Chạy lại toàn bộ ca của W010-4 trong môi trường mới. Có một ca thất bại thì bỏ phần này.

### W019-3 · Nối thành công cụ của Worker
- Công cụ không nhận tham số lệnh. Tối đa ba lần mỗi vòng; kết quả cắt còn 200 dòng và coi là dữ liệu. Bật bằng `AI_RUN_CHECKS=true`. `verify` và CI không đổi.

### W019-4 · Đo trên cùng bộ issue
- Dùng lại 10 đầu bài của TASK-012 từ SHA gốc. Không cải thiện thì tắt.

## Verification
- Tests: ca cách ly của W010-4; giới hạn số lần gọi.

## Risk / rollback
- Risk: thoát khỏi môi trường cách ly và đọc được key.
- Rollback: `AI_RUN_CHECKS=false`, thu hồi key CI nếu nghi ngờ.

## Handoff
- Chưa bắt đầu. Worker ghi Báo cáo từng gói vào đây theo [mẫu](WORKER_GUIDE.md#4-nộp-việc).
