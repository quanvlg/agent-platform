# So sánh bản MVP và bản Full

Cả hai đều là trạng thái mục tiêu, chưa có thật. MVP là hết M4, Full là hết M6. Chi tiết: [MVP](1-mvp/01-tong-quan.md) · [Full](2-full/01-tong-quan.md).

## Khuyến nghị

**Làm MVP rồi dừng lại để đo.** Full không phải một gói phải làm trọn: mỗi phần thêm vào khi số liệu cho thấy cần. Phần có khả năng đáng làm sớm nhất là cỡ M, vì nó mở rộng loại việc giao được. `run_checks` nên làm sau cùng, vì khó cách ly nhất.

## Bảng so sánh

| Khía cạnh | MVP | Full |
|---|---|---|
| Cỡ issue | S: ≤ 5 file, ≤ 150 dòng, ≤ 3 AC | Thêm M: ≤ 15 file, ≤ 400 dòng, ≤ 7 AC |
| Số task cùng lúc | Một | Một |
| Phiên model mỗi issue | 2; thêm 1 nếu cần vòng hai | Như MVP, cộng các lần gọi reviewer cho từng AC |
| Worker tự chạy test khi viết | Không; chỉ biết kết quả sau `verify` | Có, tối đa ba lần mỗi vòng, nếu M5 được duyệt |
| Kiểm chất lượng | SPEC duyệt, test khoá, CI, độ phủ dòng đổi ≥ 85%, Owner review | Thêm reviewer khác hãng (chỉ tư vấn) và mutation testing |
| Ai merge | Owner | Owner |
| Vùng tin cậy | `agent`, `verify`, `publish` | Thêm nơi chạy `run_checks` và job reviewer |
| Nơi gọi được model | `agent` | `agent` và job reviewer |
| Setup | Khó: App, environment, Tailscale, OmniRoute | Như MVP, cộng môi trường cách ly và model thứ hai |
| Vận hành | Vừa | Vừa đến khó: thêm báo động giả, ngưỡng mutation, CI lâu hơn |
| Token | Chưa có số liệu; đo ở TASK-012 | Chưa có số liệu; reviewer làm tăng, `run_checks` có thể giảm vòng hai |
| Tiêu chí nghiệm thu | AC-01 đến AC-08 đã duyệt | Chưa có; [đề xuất](2-full/05-nghiem-thu.md) chờ bạn duyệt |
| Trạng thái mã | Khung M1 và M2 đã có, phần gọi model chưa | Chưa có |

## Mỗi phần của Full giải quyết việc gì

| Phần | Chỉ nên thêm khi | Không nên thêm khi |
|---|---|---|
| Cỡ M | Cỡ S đạt ngưỡng AC-08 và bạn thường phải chia nhỏ việc một cách gượng ép | Cỡ S còn phải sửa tay nhiều |
| Reviewer khác hãng | Bạn hay tìm thấy lỗi lặp lại mà CI bỏ lọt | Lỗi chủ yếu do SPEC mơ hồ; khi đó nên bật spec critic |
| Mutation testing | Có lỗi lọt qua dù test xanh và độ phủ cao | Suite còn chậm hoặc hay chập chờn |
| `run_checks` | Xanh vòng đầu dưới 60% và nguyên nhân là lỗi mà chạy test sớm sẽ thấy | Nguyên nhân là SPEC, hạ tầng hoặc model |

## Được và mất

- **MVP** đủ để trả lời AI có tiết kiệm thời gian cho bạn không. Giới hạn là việc phải đủ nhỏ, và Worker viết code mà không tự chạy thử.
- **Full** nhận việc lớn hơn và bắt thêm lỗi. Đổi lại có thêm nơi giữ key, thêm thứ phải bảo trì và thêm kết quả cần bạn đọc.
- Cả hai đều cần bạn duyệt SPEC và merge. Bỏ bước đó không nằm trong kế hoạch.
