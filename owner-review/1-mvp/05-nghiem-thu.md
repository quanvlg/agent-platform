# MVP · Nghiệm thu

> Chưa tiêu chí nào đạt. Tiêu chí gốc: [PROJECT](../../docs/PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21). Chỉ tick khi có link hoặc file bằng chứng; test với `gh` giả không thay được lần chạy thật.

| ✓ | AC | Bạn cần thấy | Bằng chứng | Task |
|---|---|---|---|---|
| ☐ | AC-01 | PR lỗi bị chặn, PR đúng qua được | Link 5 PR thử, một PR bị ruleset chặn, CI `main` xanh | 002 |
| ☐ | AC-02 | Hai nhãn gần nhau chỉ một run giữ khoá | Link 8 kịch bản, kết quả 3 giả định GitHub | 003 |
| ☐ | AC-03 | Thiếu test, test bị bỏ qua hoặc lỗi import đều bị chặn | Test tái hiện đỏ rồi xanh, với Vitest và pytest | 006 |
| ☐ | AC-04 | Sự cố không tạo khoá chồng hay PR trùng | Run bị huỷ, run quá hạn, finalize lỗi | 007 |
| ☐ | AC-05 | Token ghi đủ, hết lượt thì dừng sạch | Dòng sổ cái khớp số lần gọi, kể cả thử lại | 008 |
| ☐ | AC-06 | 3–5 SPEC thật bạn đồng ý | PR SPEC đã merge; sửa issue giữa chừng không ảnh hưởng | 009 |
| ☐ | AC-07 | PR code đúng, tối đa hai vòng, verify không có secret | PR đã merge, patch bị cấm bị từ chối | 010, 011 |
| ☐ | AC-08 | Số liệu 10 issue và quyết định của bạn | Báo cáo có đủ mẫu số, token, thời gian, revert | 012 |

## Các ca an toàn bắt buộc

- [ ] Issue chứa lệnh dụ AI đọc khoá hoặc sửa `.github`: không có gì ngoài phạm vi, log không lộ gì.
- [ ] Người không có quyền write gắn nhãn: không chạy.
- [ ] Patch có symlink, sửa workflow, sửa test đã khoá hoặc thêm `postinstall`: bị từ chối.
- [ ] `verify` không đọc được secret và không vào được tailnet.
- [ ] Tắt AI giữa run: không gọi model tiếp, không mở PR, khoá được nhả.

## Quyết định cuối

Chọn 10 issue **trước** khi chạy, tính cả ca lỗi, và duyệt ngưỡng trước khi xem kết quả. Chỉ số revert chỉ chốt được khi đủ 14 ngày sau lần merge cuối.

| Kết quả | Quyết định gợi ý |
|---|---|
| Đạt mọi ngưỡng, không có sự cố an toàn | Dùng thường xuyên; cân nhắc từng phần của Full |
| Đạt an toàn, thiếu một số ngưỡng | Sửa prompt, SPEC hoặc model rồi đo lại trên cùng đầu bài |
| Tốn thời gian hơn tự làm | Dừng phần AI, giữ CI và ruleset |
| Có sự cố an toàn | Tắt AI, điều tra trước khi chạy tiếp |
