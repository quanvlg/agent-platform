# Full · Vận hành thêm

> Trạng thái mục tiêu, chưa có mã. Quy trình chung, dừng khẩn cấp và nâng phiên bản theo [bản MVP](../1-mvp/04-van-hanh.md).

## Việc thêm

| Khi nào | Việc |
|---|---|
| Mỗi PR | Đánh dấu ý kiến của reviewer là đúng, sai hay không có ích |
| Hằng tuần | Xem tỷ lệ báo động giả, token của reviewer và thời gian CI |
| Hằng tháng | Xem mutation còn sót nhiều ở đâu; quyết định giữ hay tắt từng phần |
| Khi đổi model hoặc prompt | Chạy lại bộ issue mẫu đã giữ từ đợt thử MVP để so sánh |

## Sự cố thêm

| Hiện tượng | Cách xử lý |
|---|---|
| Reviewer báo sai nhiều | Sửa prompt hoặc tắt; không ảnh hưởng merge |
| Reviewer hết lượt hoặc lỗi | Bỏ qua, review như bản MVP |
| Mutation testing quá lâu | Thu hẹp file, hoặc chuyển sang chạy theo lịch |
| `run_checks` lỗi | Worker tiếp tục không có phản hồi nhanh; `verify` vẫn quyết định |
| Nghi `run_checks` lộ secret hoặc có mạng | Dừng khẩn cấp, thu hồi key, tắt hẳn cho tới khi điều tra xong |
| Issue M quá hạn khoá | Chia nhỏ; tính lại timeout trước khi thử tiếp |

## Khi nào nên tắt một phần

| Phần | Tắt khi |
|---|---|
| Reviewer | Phần lớn ý kiến sai hoặc trùng với CI, hoặc token tăng mà không bắt thêm lỗi |
| Mutation | Không dẫn tới test nào có ích sau một thời gian dùng |
| `run_checks` | Xanh vòng đầu không tăng, hoặc token mỗi PR tăng |
| Cỡ M | Tỷ lệ sửa tay cao hơn rõ so với cỡ S |

Mỗi phần phải tự chứng minh giá trị bằng số liệu. Giữ một phần không có ích chỉ thêm việc vận hành.
