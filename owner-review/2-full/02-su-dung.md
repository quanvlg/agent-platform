# Full · Sử dụng

> Trạng thái mục tiêu, chưa có mã. Các bước chính giống [bản MVP](../1-mvp/02-su-dung.md); trang này chỉ ghi phần khác. Ví dụ là minh hoạ.

## Khi viết issue

Bạn vẫn viết như cũ. Boss đề xuất cỡ S hoặc M trong SPEC, bạn xác nhận khi duyệt. Việc lớn hơn M vẫn phải chia nhỏ.

| Nên chọn | Khi |
|---|---|
| S | Một module, tối đa 3 tiêu chí |
| M | Thay đổi liền mạch qua 2–3 module, tách ra sẽ có PR không dùng được một mình |

SPEC cỡ M có tới 7 tiêu chí, nên bước duyệt tốn công hơn. Nếu bạn không đọc kỹ hết được, hãy chia thành nhiều issue S.

## Khi Worker viết code

Bạn không phải làm gì thêm. Nếu `run_checks` được bật, Worker gọi kiểm tra tối đa ba lần mỗi vòng. Kết quả này chỉ giúp Worker sửa sớm; `verify` và CI vẫn chạy lại đầy đủ.

## Khi review PR

PR có thêm hai nguồn thông tin:

```markdown
Reviewer (tư vấn)
- AC1: đạt · src/slug.ts:12
- AC2: chưa rõ · chưa thấy xử lý nhiều dấu gạch liền nhau
- AC3: đạt · src/slug.ts:20

Mutation testing
- Phát hiện 17/20 thay đổi cố ý · sót: src/slug.ts:15, 15, 23
```

| Bạn thấy | Nên làm |
|---|---|
| Reviewer nói "chưa đạt" kèm dòng code | Đọc dòng đó trước. Đúng thì yêu cầu sửa; sai thì ghi là báo động giả |
| Reviewer nói "đạt" | Vẫn tự review; đây không phải phê duyệt |
| Mutation còn sót ở logic quan trọng | Cần thêm test |
| Mutation còn sót nhưng không đổi hành vi | Bỏ qua, ghi lý do |
| Reviewer không chạy được | Vẫn merge được nếu CI bắt buộc xanh |

Ghi lại ý kiến nào của reviewer có ích. Đó là căn cứ để giữ hay tắt nó.
