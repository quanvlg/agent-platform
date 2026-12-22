# Owner review

Bộ tài liệu để Owner xem dự án trông ra sao khi hoàn thành và kế hoạch hiện tại có hợp lý không. Viết ngày 22/12/2026 tại commit `c0612c6`. Nguồn chính thức vẫn là `docs/` và `PROGRESS.md`; khi khác nhau thì theo nguồn chính thức.

> **Chưa có thật:** hai folder mô tả trạng thái mục tiêu. Hiện mới có CI, khoá, dọn khoá và sổ cái; phần gọi model và mở PR còn giả lập.

## Kết luận chính

1. Kiến trúc tốt, nên giữ. Điểm mạnh nhất là code do AI viết không chạy trên máy có key hoặc quyền ghi.
2. Rủi ro lớn nhất không phải kỹ thuật mà là chưa biết AI viết có đủ tốt không. Nên thử tay 2–3 issue ngay sau TASK-002.
3. Workflow mẫu chưa truyền secret cho phần dùng chung. Theo tài liệu GitHub, TASK-003 sẽ hỏng nếu không sửa.
4. Setup khó ở GitHub App, environment, Tailscale và OmniRoute. Dùng hằng ngày thì dễ.
5. Làm MVP, đo 10 issue, rồi mới quyết định từng phần của Full.

## Thứ tự đọc

1. [Đánh giá](danh-gia.md): mạnh, yếu, độ khó, soát kế hoạch, đề xuất.
2. [So sánh MVP và Full](so-sanh.md).
3. Từng bản, năm file cùng thứ tự:

| Nội dung | MVP | Full |
|---|---|---|
| Tổng quan | [Mở](1-mvp/01-tong-quan.md) | [Mở](2-full/01-tong-quan.md) |
| Sử dụng | [Mở](1-mvp/02-su-dung.md) | [Mở](2-full/02-su-dung.md) |
| Cài đặt | [Mở](1-mvp/03-cai-dat.md) | [Mở](2-full/03-cai-dat.md) |
| Vận hành | [Mở](1-mvp/04-van-hanh.md) | [Mở](2-full/04-van-hanh.md) |
| Nghiệm thu | [Mở](1-mvp/05-nghiem-thu.md) | [Mở](2-full/05-nghiem-thu.md) |

## Quyết định cần bạn

| # | Câu hỏi | Khuyến nghị |
|---|---|---|
| 1 | Sửa cách truyền secret và ADR-005 trong TASK-002? | Có |
| 2 | Thêm đợt thử tay 2–3 issue sau TASK-002? | Có |
| 3 | Điều khoản gói thuê bao có cho phép dùng tự động qua OmniRoute không? | Bạn kiểm tra trước đợt thử tay |
| 4 | Bổ sung các điểm V-05, V-07 đến V-10 vào task có sẵn? | Có |
| 5 | Kiểm Python bằng dự án mẫu nhỏ trong platform? | Có |

Bạn duyệt mục nào thì mục đó mới được đưa vào `docs/DELIVERY_PLAN.md`.
