# Đề xuất đưa [chức năng / nhóm task] vào main

**Đề xuất** — [Chưa sẵn sàng / Sẵn sàng trình duyệt]. [Lý do và quyết định cần xin]

- Phạm vi `agent-platform` — `main` [SHA đầy đủ] ← `testing` [SHA đầy đủ]
- [Link so sánh] · [Số PR, danh sách liên kết] · [Số task, danh sách ID] · [Commit ngoài PR]
- Mục tiêu, ảnh hưởng đến người dùng và lý do gộp cùng đợt (giải trình nếu vượt ~400 dòng)

## Kết quả đã kiểm chứng

Mỗi dòng nêu hành vi quan sát được và liên kết bằng chứng. Ghi “Không có” nếu nhóm trống. Đưa phần mới có mã nhưng chưa kiểm chứng vào mục còn tồn.

| Nhóm | Trước và sau, phạm vi sử dụng | Task / PR | Bằng chứng |
|---|---|---|---|
| Tính năng hoàn thiện | | | |
| Nâng cấp | | | |
| Sửa lỗi và kiểm tra hồi quy | | | |
| Tài liệu, cấu hình, CI và thay đổi khác | | | |

## Kiểm chứng và rủi ro

- CI trên SHA testing, review và kiểm tra tích hợp giữa các PR (link, môi trường, kết quả đạt / lỗi / bỏ qua)
- Phần chưa hoàn thiện, chưa kiểm và lý do, giới hạn, phụ thuộc, blocker, người xử lý
- Tương thích, bảo mật, dữ liệu, migration, tác động vận hành và cách rollback
- PR đang mở chưa thuộc đợt (nếu liên quan)

## Quyết định trước khi mở PR

- [Chờ duyệt / Hoãn / Đã duyệt] · [Owner hoặc Boss Control được ủy quyền] · [Thời điểm và bằng chứng]
- Cặp SHA được duyệt [main] ← [testing] · Agent được giao mở và merge [tên]
- Điều kiện kèm theo [nếu có]. Nếu SHA thay đổi, trình duyệt lại.

## Theo dõi sau khi mở PR

- PR tổng hợp, review, CI và lần đối chiếu hai SHA cuối
- SHA merge, CI main, đồng bộ testing, CI sau đồng bộ và việc còn lại
