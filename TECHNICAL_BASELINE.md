# TECHNICAL_BASELINE.md — Minimal Technical Standards

Baseline này quy định kết quả kỹ thuật cần đạt, không bắt buộc tạo sẵn framework hoặc layer. Áp dụng theo quy mô và rủi ro.

## 1. Code quality and design

- Ưu tiên code rõ ràng, ít bất ngờ, trách nhiệm module dễ hiểu.
- Hàm/module có phạm vi hợp lý; tránh coupling và circular dependency.
- Không duplicate logic quan trọng; cũng không tạo abstraction cho một trường hợp đơn giản.
- Tên thể hiện ý nghĩa nghiệp vụ/kỹ thuật.
- Xóa dead code và debug artifacts thuộc phạm vi thay đổi.
- Comment giải thích lý do/constraint, không diễn giải lại code.

## 2. Configuration and dependencies

- Quản lý cấu hình tập trung theo stack.
- Validate cấu hình bắt buộc khi startup; fail fast với thông báo không lộ secret.
- Tách cấu hình theo môi trường khi cần.
- Không hardcode secret; cung cấp mẫu cấu hình an toàn nếu dùng env file.
- Chỉ thêm dependency khi có nhu cầu rõ; kiểm tra maintenance, license và security phù hợp.

## 3. Logging and errors

- Log startup/shutdown, xử lý quan trọng, state transition và lỗi cần truy vết.
- Ưu tiên structured logs; thêm correlation/request/job ID khi hữu ích.
- Không log password, token, secret hoặc dữ liệu cá nhân/nhạy cảm (danh mục: `docs/SECURITY.md`).
- Không nuốt exception. Xử lý tại nơi có đủ ngữ cảnh hoặc propagate.
- Chuẩn hóa error response tại boundary; không trả stack trace/internal detail cho người dùng.
- Phân biệt validation/business, external dependency và internal/system errors.

## 4. External I/O and data safety

- External I/O cần timeout phù hợp.
- Retry có giới hạn, backoff và chỉ áp dụng khi an toàn.
- Không retry mù thao tác ghi không idempotent.
- Xem xét idempotency, concurrency và duplicate processing ở luồng có nguy cơ ghi trùng/sai trạng thái.
- Migration cần kiểm tra tương thích, backup/recovery và kế hoạch rollback phù hợp rủi ro.

## 5. Architecture and contracts

- Tách business logic, persistence và external integration khi độ phức tạp thực sự yêu cầu.
- Xác định input/output và contract tại ranh giới module/service.
- Validate dữ liệu tại trust boundary.
- Tránh chia tầng hình thức hoặc repository/service wrapper không tạo giá trị.
- Document kiến trúc thực tế; không biến giả định thành sự thật.

## 6. Utils and developer tooling

- `utils` chỉ chứa tiện ích kỹ thuật nhỏ, dùng chung có lý do rõ.
- Không biến `utils` thành nơi gom business logic hoặc code không biết đặt đâu.
- Shared tooling nên có owner, mục đích và cách sử dụng rõ.
- Dev scripts tách khỏi runtime code; script phá hủy cần cảnh báo và xác nhận phù hợp.
- Không xây internal framework khi một script hoặc thư viện chuẩn đã đủ.

## 7. Testing and operations

- Test business rules, core flows, error paths và regression quan trọng; chiến lược chi tiết: `docs/TEST_STRATEGY.md`.
- Unit test cho logic cô lập; integration test cho ranh giới thật; E2E/smoke test cho luồng quan trọng khi phù hợp.
- Test phải deterministic, độc lập và có assertion có ý nghĩa.
- Health/readiness checks chỉ thêm khi môi trường vận hành cần.
- Có cách quan sát lỗi và xác định trạng thái service/worker phù hợp.
- Không tuyên bố production-ready chỉ vì unit tests pass.

## 8. Baseline review

Trước khi hoàn thành thay đổi, kiểm tra:
- [ ] Thiết kế đơn giản, không thêm complexity vô ích.
- [ ] Config/secrets được xử lý an toàn.
- [ ] Error/log đủ để điều tra, không lộ dữ liệu.
- [ ] Boundary và data contract rõ.
- [ ] Timeout/retry/idempotency được xem xét khi cần.
- [ ] Test phù hợp đã chạy.
- [ ] Không có thay đổi ngoài scope.

Không tạo logger framework, retry engine, healthcheck platform, repository layer hoặc abstraction chỉ để tick checklist.
