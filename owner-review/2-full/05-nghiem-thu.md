# Full · Nghiệm thu

> **Đề xuất, chờ bạn duyệt.** `docs/PROJECT.md` chưa có tiêu chí cho M5 và M6. Mã F-01 đến F-06 chỉ dùng trong tài liệu này.

## Điều kiện bắt đầu

- [ ] AC-01 đến AC-08 của [MVP](../1-mvp/05-nghiem-thu.md) đã đạt.
- [ ] Bạn đã quyết định làm phần nào, dựa trên số liệu 10 issue.
- [ ] Đã giữ lại đầu bài và kết quả của 10 issue để so sánh.

## Tiêu chí đề xuất

| ✓ | Mã | Phần | Đạt khi |
|---|---|---|---|
| ☐ | F-01 | M5 | Có quyết định bằng văn bản: làm hoặc bỏ `run_checks`, kèm nguyên nhân các lần không xanh vòng đầu |
| ☐ | F-02 | `run_checks` | Code thử không đọc được secret, không ra mạng, không ghi được GitHub; quá ba lần thì bị từ chối |
| ☐ | F-03 | `run_checks` | Trên cùng bộ issue, xanh vòng đầu tăng và token mỗi PR không tăng |
| ☐ | F-04 | Reviewer | Bắt được lỗi gieo sẵn; tỷ lệ báo động giả dưới ngưỡng bạn duyệt; lỗi reviewer không chặn merge |
| ☐ | F-05 | Mutation | Phát hiện mutation đã biết theo ngưỡng bạn duyệt; thời gian CI trong giới hạn bạn đặt |
| ☐ | F-06 | Cỡ M | Một đợt issue M đạt ngưỡng bạn duyệt trước, không quá hạn khoá |

F-02 và F-03 chỉ áp dụng khi F-01 quyết định làm. Bỏ một phần kèm lý do cũng được tính là hoàn thành phần đó.

## Ngưỡng cần bạn chốt sau MVP

| Ngưỡng | Vì sao chưa đề xuất số |
|---|---|
| Báo động giả của reviewer | Chưa có dữ liệu |
| Điểm mutation | Phụ thuộc công cụ và code của repo |
| Thời gian CI tối đa | Chưa đo CI trên repo sản phẩm |
| Số issue M và mức đạt | Nên dựa trên kết quả thật của cỡ S |

## Bản Full được coi là xong khi

Mỗi phần trong bốn phần đã được làm và đạt, hoặc bị bỏ với lý do và số liệu. Không cần có đủ cả bốn.
