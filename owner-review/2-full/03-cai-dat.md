# Full · Cài đặt thêm

> Trạng thái mục tiêu, chưa có mã, nên trang này nêu việc cần làm chứ chưa có lệnh. Phải xong [cài đặt MVP](../1-mvp/03-cai-dat.md) và đạt AC-08 trước.

Bật từng phần một, đo xong mới bật phần tiếp theo. Bật cùng lúc thì không biết phần nào có ích.

## Thứ tự gợi ý

| # | Phần | Việc cần làm | Độ khó | Kiểm thế nào |
|---|---|---|---|---|
| 1 | Cỡ M | Duyệt giới hạn; chọn model mạnh hơn; tính lại timeout và thời hạn khoá | Vừa | Vài issue M chạy hết hai vòng mà không quá hạn khoá |
| 2 | Reviewer khác hãng | Chọn model; thêm `review.yml` và key riêng; giới hạn token | Vừa | PR có lỗi gieo sẵn được phát hiện; reviewer lỗi không chặn merge |
| 3 | Mutation testing | Chọn công cụ cho TypeScript và Python; chỉ chạy trên file thay đổi; duyệt ngưỡng | Vừa | Mutation đã biết bị phát hiện; thời gian CI chấp nhận được |
| 4 | `run_checks` | Chọn cách cách ly; viết kế hoạch rủi ro cao; review độc lập | Khó | Code thử đọc secret, gọi mạng và ghi GitHub đều thất bại |

Reviewer có thể lên trước cỡ M nếu đợt thử cho thấy bạn hay bắt được lỗi mà CI bỏ lọt.

## Quyền và secret thêm vào

| Phần | Thêm gì | Giữ an toàn |
|---|---|---|
| Reviewer | Key model riêng, đường vào tailnet, quyền ghi check và comment | Tách job gọi model khỏi job ghi kết quả; diff là dữ liệu không tin cậy |
| `run_checks` | Môi trường dùng một lần | Không secret, không mạng, không quyền ghi; chỉ trả kết quả đã cắt gọn |
| Mutation, cỡ M | Không thêm secret | Chạy trong CI như test thường |

## Cần quyết định trước khi bắt đầu

- Hãng và model cho reviewer; điều khoản cho phép gửi diff tới hãng đó.
- Công cụ mutation và ngưỡng đạt. Thiết kế hiện chưa chọn.
- Cách cách ly `run_checks`. Không chứng minh được thì bỏ phần này.

## Tắt từng phần

Mỗi phần cần một công tắc riêng, và tắt xong hệ thống phải trở lại đúng hành vi của MVP. Yêu cầu này nên có trong SPEC của từng phần.
