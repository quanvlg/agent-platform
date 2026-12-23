# QUALITY_GATES.md — Definition of Quality

## 1. Gate model

Mọi thay đổi phải qua các gate tương ứng với mức rủi ro của nó. Không bắt sửa typo hay sửa tài liệu phải chạy checklist nặng.

| Gate | Kiểm tra | Bằng chứng |
|---|---|---|
| G0 — Ready | Scope, AC, dependency rõ ràng | Task file / SPEC |
| G1 — Implementation | Code đúng phạm vi, review được | Diff / commit |
| G2 — Automated | Test, lint, typecheck/build (nếu có) | CI output |
| G3 — Integration | Tích hợp/contract thật, nếu bị ảnh hưởng | Bằng chứng test/smoke |
| G4 — Review | Tính đúng, bảo mật, khả năng bảo trì | Review record |
| G5 — Release | Phê duyệt; migration/rollback/monitoring nếu cần | Release record |

## 2. Mức rủi ro

Phân loại theo tác động thực tế, không theo số dòng code. Ghi mức rủi ro vào trường `Risk` của task file.

| Mức | Ví dụ | Gate bắt buộc |
|---|---|---|
| **Low** | typo, chỉ sửa tài liệu, thay đổi không ảnh hưởng runtime | G1, G2 (nếu có CI), tự review diff |
| **Medium** | business logic, API contract, UI flow, query DB | G0–G4; test tự động cho phần bị ảnh hưởng; regression check; review độc lập khi phù hợp |
| **High** | auth/authz, dữ liệu nhạy cảm, thanh toán, migration phá hủy, hạ tầng production | G0–G5; SPEC/AC được Owner duyệt; test plan viết trước khi code; bug hunt (`docs/TEST_STRATEGY.md` §9), kết quả ghi trong Handoff; review độc lập; kiểm chứng trên staging nếu khả thi; có backup/rollback và phê duyệt rõ trước khi đụng production |

## 3. Definition of Done và điều kiện merge

Task chỉ được `Done` khi:
- [ ] Mọi AC đã đạt, có bằng chứng ghi trong mục Handoff. `scripts/check-progress.sh` sẽ chặn nếu còn AC chưa tick.
- [ ] Các required check của CI đã pass. Test mới hoặc test bị sửa đều có lý do.
- [ ] Gate tương ứng mức rủi ro đã đạt.
- [ ] Tài liệu bị ảnh hưởng (`docs/*`, bảng lệnh trong `CLAUDE.md`) đã được cập nhật.
- [ ] Không còn thay đổi ngoài scope chưa được giải thích, không còn dead code hay debug artifact.
- [ ] `PROGRESS.md` và task file đã cập nhật trạng thái.

### Điều kiện theo nhánh đích của agent-platform

- **Vào `testing`**. Kiểm AC của phần việc đã giao, Handoff hoặc báo cáo gói, review theo mức rủi ro và `ci-gate` xanh trên PR hiện tại. Medium/High phải có review độc lập theo CLAUDE §6. Giữ nguyên các bước cần Owner. Có thể merge một gói đủ điều kiện khi task còn gói khác.
- **Vào `main`**. Kiểm toàn bộ diff từ `testing`, bằng chứng tích hợp và rủi ro giữa các PR. Trước khi mở PR cần CI xanh trên `testing`, [báo cáo](templates/MAIN_PR_REPORT.md), phê duyệt và phân công theo [AGENTS §5](AGENTS.md). Trước merge kiểm lại hai SHA, review và CI của chính PR tổng hợp. Task `Done` chưa chứng minh thay đổi đã vào `main`.
- CI thiếu, đang chạy, bị hủy hoặc thất bại đều chưa đạt. Không dùng kết quả của SHA cũ. Không bỏ qua quy tắc nhánh hay check bắt buộc.

**Kích thước PR:** mặc định ≤ ~400 dòng diff, không tính lock file và file sinh tự động. Vượt ngưỡng thì tách PR, hoặc giải thích trong PR vì sao không tách được. PR tổng hợp vượt ngưỡng phải giải thích vì sao cần đưa cùng đợt và dẫn đủ PR thành phần đã review. Ngưỡng có thể chỉnh theo dự án, phải ghi lại thành quyết định trong `PROGRESS.md`.

Không đề xuất merge khi còn lỗi nghiêm trọng, CI fail hoặc chưa chạy, thay đổi bảo mật/dữ liệu chưa được review, hoặc có tuyên bố kiểm chứng mà không có bằng chứng.
Ngoại lệ chỉ do Human Owner duyệt, phải ghi rõ lý do và rủi ro. Không được gọi ngoại lệ là "pass".

## 4. Test integrity (nguồn gốc)

- Không xóa, skip, nới assertion hay sửa giá trị expected chỉ để CI xanh.
- Nếu test thật sự sai hoặc lỗi thời: sửa trong commit riêng, ghi lý do và đưa qua review.
- Không mock chính hành vi đang cần kiểm chứng. Không mock toàn bộ boundary rồi tuyên bố đã kiểm chứng integration.
- Ghi rõ từng test thuộc loại nào (unit, integration, E2E, smoke), lệnh thực tế đã chạy và môi trường chạy.
- Test bị skip phải có lý do, owner và task xử lý. Không skip vô thời hạn.

## 5. Release readiness

Tùy theo thay đổi, xác nhận:
- [ ] Release artifact/version đã xác định.
- [ ] Config và secret đã sẵn sàng ở môi trường đích.
- [ ] Đã đánh giá migration, backup và rollback.
- [ ] Có smoke test và monitoring phù hợp.
- [ ] Đã xác định người phê duyệt release.

## 6. Quality metrics (dùng thận trọng)

Có thể theo dõi:
- Tỷ lệ task đạt AC ngay lần review đầu.
- Số defect/regression sau merge.
- Thời gian từ Ready đến Done.
- Tỷ lệ CI pass.
- Số lần task bị reopen.
- Coverage của phần quan trọng.

Không biến coverage, số test, số dòng code, số commit hay số task thành mục tiêu tự thân.
