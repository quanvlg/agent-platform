# Full · Tổng quan

> Trạng thái mục tiêu khi hết M6. **Chưa có mã cho phần nào ở trang này.** Phần không nhắc tới giống [bản MVP](../1-mvp/01-tong-quan.md). M5 và M6 đều có thể bỏ qua nếu số liệu không cho thấy cần.

## Thêm gì so với MVP

| Phần | Mốc | Tác dụng |
|---|---|---|
| `run_checks` | M5 | Worker yêu cầu chạy kiểm tra khi đang viết, thay vì đợi hết vòng |
| Reviewer khác hãng | M6 | Model của hãng khác đối chiếu PR với từng tiêu chí, chỉ tư vấn |
| Mutation testing | M6 | Cố ý làm hỏng code để xem test có phát hiện không |
| Cỡ M | M6 | Nhận việc tới 15 file, 400 dòng, 7 tiêu chí, ba module |

```mermaid
flowchart LR
  P[SPEC đã duyệt<br/>S hoặc M] --> W[Worker viết code]
  W <-->|run_checks<br/>tối đa 3 lần| S[Môi trường tách riêng<br/>không secret, không mạng]
  W --> V[verify] -->|Lỗi, còn lượt| W
  V -->|Đạt| PR[PR code]
  PR --> CI[CI và mutation testing]
  PR --> R[Reviewer khác hãng<br/>tư vấn]
  CI --> O[Bạn review, merge]
  R -.-> O
```

## Điều không đổi

- Bạn vẫn duyệt SPEC và merge. Reviewer không chặn và không tự merge.
- Mỗi repo vẫn chạy một task tại một thời điểm, tối đa hai vòng.
- Code của AI vẫn không chạy trên máy có key hoặc quyền ghi. `run_checks` phải giữ đúng quy tắc này, nếu không thì để tắt.

## Điểm khó nhất

Worker chạy trong vùng `agent`, nơi vào được tailnet. `run_checks` cần chạy code vừa viết, nên phải chuyển sang nơi khác rồi trả kết quả về giữa phiên. Thiết kế hiện chỉ nêu yêu cầu cách ly, **chưa chọn cách làm**. Đây là lý do nên làm phần này sau cùng.

## Vẫn nằm ngoài Full

| Phần | Tín hiệu để cân nhắc |
|---|---|
| Chạy song song nhiều task | Thường xuyên có ≥ 3 task chờ và xanh vòng đầu ≥ 70% trong 4 tuần |
| Tự động release, deploy | Release tay hơn một lần mỗi tuần, hoặc từng lỗi vì làm tay |
| Runner riêng | Cài thư viện mất trên 5 phút, hoặc test cần database |
| Repo private | Có code hoặc dữ liệu không được công khai |

Nguồn: [DESIGN_v2 "Những thứ để sau"](../../docs/DESIGN_v2.md#những-thứ-để-sau).
