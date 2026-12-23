# MVP · Vận hành và sự cố

> Trạng thái mục tiêu. Khoá, dọn khoá và sổ cái đã có mã, chưa kiểm trên GitHub thật. Phần token, hết lượt và PR trùng thuộc TASK-007 và TASK-008.

## Việc thường xuyên

| Khi nào | Việc |
|---|---|
| Mỗi issue | Duyệt SPEC, review PR, ghi thời gian đã bỏ ra và việc sửa tay |
| Hằng tuần, trong đợt thử | Đối chiếu sổ cái với tab Actions và danh sách PR; bổ sung dòng thiếu |
| Hằng tuần | Xem PR của Dependabot; kiểm lịch `janitor` còn chạy |
| Khi nâng platform | Làm theo mục "Nâng phiên bản" |
| Định kỳ, chu kỳ do bạn chốt | Thay khoá App, Tailscale và OmniRoute |

## Dừng khẩn cấp

1. Đặt biến repo `AI_ENABLED=false`. Task mới bị chặn; dọn khoá vẫn chạy.
2. Huỷ run đang chạy trong tab Actions.
3. Nghi lộ khoá thì làm các bước còn lại ở [SECURITY](../../docs/SECURITY.md#dừng-khẩn-cấp): thu hồi khoá App, khoá OmniRoute của CI, OAuth client và auth key lạ của Tailscale, rồi gỡ node `tag:ci` và máy lạ.

Bước 1 không dừng ngay run đang chạy. Theo thiết kế, hệ thống kiểm lại công tắc trước mỗi lần gọi model và trước khi mở PR.

## Xử lý sự cố

| Hiện tượng | Kiểm gì | Cách xử lý |
|---|---|---|
| Kẹt ở `ai:running` | Run còn chạy không? | Còn chạy thì chờ hoặc huỷ. Đã xong thì chạy tay workflow `janitor` |
| Luôn báo bận | Ref `refs/locks/ai` thuộc run nào | Chạy `janitor`. Không tự xoá ref khi chưa rõ chủ khoá |
| OmniRoute không phản hồi | Máy, tailnet, key OmniRoute | Sửa kết nối rồi gắn lại nhãn |
| Hết lượt model | Hạn mức của gói | Chờ có lượt; hệ thống không tự gọi lại |
| Có PR nhưng issue báo lỗi | PR, SHA và dòng sổ cái | Dùng PR đó, bổ sung sổ cái; không tạo PR thứ hai |
| Janitor không chạy | Tab Actions, workflow `janitor` | GitHub có thể trễ lịch, và tắt lịch của repo public sau 60 ngày không hoạt động. Bật lại hoặc chạy tay |

## Nâng phiên bản platform

1. Xem [báo cáo đợt](../../templates/MAIN_PR_REPORT.md) từ `testing`. Bạn hoặc Boss Control được ủy quyền duyệt hai SHA và giao agent mở, merge PR vào `main` theo [RUNBOOK §1](../../docs/RUNBOOK.md). Chờ CI trên `main` xanh trước khi nâng phiên bản.
2. Trong repo sản phẩm, mở PR đổi SHA ở **cả** `uses:` và `platform_ref` của cả ba workflow.
3. CI xanh thì merge, rồi chạy một issue nhỏ để thử.

**Quay lại bản cũ:** trả cả hai SHA về giá trị trước, theo [quy trình rollback](../../docs/ARCHITECTURE.md#migration-and-rollback).

## Số liệu cần theo dõi

| Chỉ số | Ngưỡng đề xuất cho 10 issue |
|---|---|
| Issue có PR được merge | ≥ 8/10 |
| Xanh ngay vòng đầu | ≥ 6/10 |
| PR phải sửa tay | ≤ 30% |
| Thời gian của bạn | ≤ 15 phút mỗi issue, tiết kiệm ≥ 30% |
| Token mỗi PR được merge | Lấy làm mốc |
| Revert trong 14 ngày | Báo tử số và mẫu số |

Cách tính nằm ở [DESIGN_v2](../../docs/DESIGN_v2.md#đối-soát-và-đo-lường). Không điền 0 khi thiếu số liệu.
