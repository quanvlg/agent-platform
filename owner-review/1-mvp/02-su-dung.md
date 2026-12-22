# MVP · Sử dụng: từ issue tới merge

> Trạng thái mục tiêu. Hôm nay gắn nhãn chỉ chạy bản giả lập, chưa sinh SPEC hay PR. Ví dụ dưới đây là minh hoạ, không phải kết quả thật.

## 1. Viết issue

Một issue tốt nêu vấn đề, kết quả mong muốn và điều không làm. Ví dụ issue #42:

```markdown
Tiêu đề: Tạo slug từ tiêu đề bài viết

Hiện URL bài viết dùng ID nên khó đọc.
Cần một hàm nhận tiêu đề và trả về slug.
- "Xin chào Việt Nam" → "xin-chao-viet-nam"
- Chuỗi rỗng hoặc chỉ có ký tự đặc biệt → báo lỗi rõ ràng

Không làm: xử lý slug trùng, đổi URL cũ.
```

Không ghi mật khẩu, khoá hay dữ liệu riêng tư, vì issue là công khai.

## 2. Gắn `ai:plan`

Nhãn đổi thành `ai:running`. Nội dung issue được chốt lúc này; sửa sau đó không có tác dụng với lần chạy đang diễn ra. Xong thì có PR SPEC và nhãn `ai:done`.

Phần cần đọc nhất trong SPEC:

```markdown
---
id: "42"
status: approved
size: S
---
## Acceptance criteria
- [ ] AC1: Tiêu đề có dấu cho ra slug không dấu, nối bằng "-"
- [ ] AC2: Khoảng trắng và ký tự đặc biệt liền nhau thành một dấu "-"
- [ ] AC3: Đầu vào không tạo được slug thì ném lỗi có thông báo

## AC → test
| AC | Test ID | File |
|---|---|---|
| AC1 | slug-ac1 | tests/acceptance/42/slug.test.ts |
```

## 3. Duyệt SPEC

Đây là bước quan trọng nhất, vì SPEC sai thì code đúng SPEC vẫn sai. Kiểm:

- Các tiêu chí có đúng điều bạn muốn, và có đủ trường hợp lỗi không?
- Có việc nào bạn không yêu cầu không?
- CI xanh nghĩa là test đang đỏ đúng cách: chưa có code nên test phải thất bại.

Đồng ý thì merge. Cần sửa thì đóng PR, sửa issue rồi gắn lại `ai:plan`. Việc thuộc nhóm rủi ro cao thì đọc cả mã test.

## 4. Gắn `ai:build`

Worker viết code, `verify` chạy lint, kiểm kiểu và test trên máy sạch. Nếu lỗi sửa được bằng code, Worker có thêm một vòng. Đạt thì có PR code.

## 5. Review và merge PR code

PR mẫu:

```markdown
#44 Tạo slug từ tiêu đề bài viết (issue #42)
Thay đổi: 2 file, 61 dòng. SPEC 42 chuyển approved → done.
Kiểm tra: AC1, AC2, AC3 đạt; ci / ci-gate xanh.
Vòng: 1/2.
```

Kiểm bốn điều: đúng phạm vi, dễ hiểu, không có phần thừa, và bạn sẵn sàng bảo trì nó. Đạt thì duyệt và merge. Nếu bạn sửa tay, ghi lại để tính vào số liệu.

## Khi không thành công

| Bạn thấy | Nghĩa là | Làm gì |
|---|---|---|
| Comment "AI đang bận" | Task khác đang chạy | Gắn lại nhãn khi task kia xong |
| `ai:failed` kèm lý do | Hết hai vòng, lỗi hạ tầng hoặc hết lượt | Đọc lý do; sửa nguyên nhân rồi gắn lại nhãn |
| Nhãn bị gỡ, không chạy | Issue không do chủ repo viết | Tự viết lại issue |
| Không có gì xảy ra | AI đang tắt, hoặc người gắn nhãn thiếu quyền | Xem run `agent` trong tab Actions |

## Việc phù hợp và không phù hợp

- **Phù hợp:** hàm có đầu vào, đầu ra rõ; sửa lỗi có cách tái hiện; thêm kiểm tra dữ liệu.
- **Không phù hợp:** đổi kiến trúc, đăng nhập và phân quyền, migration, thêm thư viện, giao diện cần đánh giá bằng mắt.
