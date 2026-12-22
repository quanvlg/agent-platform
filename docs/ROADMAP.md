# ROADMAP — Lộ trình MVP và Full

Trang này cho thấy đi qua những chặng nào, ai làm gì và khi nào được đi tiếp. Trạng thái thật nằm ở [PROGRESS](../PROGRESS.md); phân công ở [DELIVERY_PLAN](DELIVERY_PLAN.md); chi tiết từng gói nằm trong file task.

Không ghi ngày dự kiến: tốc độ phụ thuộc vào lúc Owner cài đặt và duyệt, chưa có số liệu để ước tính. Mốc duy nhất biết trước là MVP chỉ chốt được khi đủ 14 ngày sau lần merge cuối của đợt 10 issue.

## Toàn cảnh

```mermaid
flowchart TD
  A[Chặng 1 · Nền CI<br/>TASK-002] --> B[Chặng 2a · Thử AI bằng tay<br/>TASK-014]
  A --> C[Chặng 2b · Khoá chạy thật<br/>TASK-003]
  B --> G1{Owner: AI viết<br/>đủ tốt?}
  G1 -->|Không| X[Dừng phần AI<br/>giữ CI và ruleset]
  G1 -->|Có| D[Chặng 3 · Độ tin cậy<br/>TASK-006, 007, 008]
  C --> D
  D --> E[Chặng 4 · ai:plan<br/>TASK-009]
  E --> F[Chặng 5 · ai:build<br/>TASK-010, 011]
  F --> H[Chặng 6 · Đo 10 issue<br/>TASK-012]
  H --> G2{Owner: đạt ngưỡng?}
  G2 -->|Không| R[Sửa và đo lại<br/>hoặc dừng]
  G2 -->|Có: MVP xong| I[Chọn phần Full<br/>TASK-015]
  I --> J[Cỡ M · 016]
  J --> K[Reviewer · 017]
  K --> L[Mutation · 018]
  L --> M[run_checks · 019]
```

Bốn phần cuối làm lần lượt; phần nào TASK-015 không chọn thì bỏ qua.

## Lộ trình MVP

| Chặng | Task | Có được gì khi xong | Owner cần làm | Điều kiện đi tiếp |
|---|---|---|---|---|
| 1 | 002 | Mọi PR phải qua CI; dùng được ngay kể cả khi không có AI | Áp ruleset | 5 PR thử đúng bảng |
| 2a | 014 | Biết sớm AI viết tốt tới đâu | Xác nhận điều khoản, chọn 3 issue, quyết định | Owner ghi "tiếp tục" |
| 2b | 003 | Khoá, dọn khoá, sổ cái chạy trên GitHub thật | Tạo App, environment, Tailscale | 8 kịch bản và 3 giả định có kết luận |
| 3 | 006, 007, 008 | CI đọc đúng từng test; sự cố không tạo khoá chồng hay PR trùng; đo được token | Duyệt kế hoạch 007, 008 | Mọi AC có bằng chứng |
| 4 | 009 | Gắn nhãn là có PR SPEC | Chọn model, cấp key, duyệt 3–5 SPEC | Không lộ key, SPEC dùng được |
| 5 | 010, 011 | Gắn nhãn là có PR code | Duyệt kế hoạch, merge PR thử | Sáu ca publish và các ca cách ly đạt |
| 6 | 012 | Số liệu 10 issue | Chốt ngưỡng trước, ghi thời gian, quyết định | Đủ 14 ngày theo dõi |

## Lộ trình Full

Chỉ bắt đầu sau MVP. Các gói hiện là khung; W015-3 sẽ viết chi tiết cho phần được chọn.

| Thứ tự | Task | Phần | Công tắc tắt |
|---|---|---|---|
| 1 | 015 | Phân tích số liệu, chọn phần đáng làm | — |
| 2 | 016 | Issue cỡ M | `AI_ALLOW_M` |
| 3 | 017 | Reviewer khác hãng, chỉ tư vấn | `AI_REVIEW_ENABLED` |
| 4 | 018 | Mutation testing | input của CI |
| 5 | 019 | `run_checks` | `AI_RUN_CHECKS` |

Mỗi lúc chỉ bật thêm một phần, đo xong mới bật phần tiếp theo. So sánh hai bản: [owner-review](../owner-review/so-sanh.md).

## Chia việc cho nhiều worker

Số worker tối đa có ích ở mỗi đợt, vì các gói trong cùng ô không sửa trùng file:

| Đợt | Làm song song | Số worker | Ghi chú |
|---|---|---|---|
| 1 | W002-1 · W002-2 | 2 | Owner làm W014-1 cùng lúc |
| 2 | W002-3 · W002-4 | 2 | |
| 3 | W002-5 → W002-6 | 1 | Cần repo thử |
| 4 | W014-2 · W003-1 · W003-2 | 3 | Sau đó Owner làm W003-3 |
| 5 | W014-3 → W014-4, rồi W003-4 → W003-5 | 1–2 | Hai việc đều cần repo thử nên xếp hàng |
| 6 | W006-1 · W006-3 · W007-1 · W007-3 · W007-4 | 5 | Đợt song song rộng nhất |
| 7 | W006-2 · W007-2 | 2 | Rồi W007-5 |
| 8 | W008-1 · W008-2 · W008-3 | 3 | Rồi W008-4 |
| 9 | W009-1 · W009-2 · W009-3 | 3 | Owner làm W009-0 trước. Rồi W009-4 → W009-5 → W009-6 |
| 10 | W010-1 · W010-2 · W011-1 | 3 | Rồi W010-3 → W010-4 → W011-2 → W011-3 |
| 11 | W012-1 | 1 | Owner làm W012-2 cùng lúc, rồi W012-3 → W012-4 |

Ba việc luôn làm lần lượt: dùng repo thử, sửa `agent.yml`, và nâng SHA platform ở repo thử. Thêm worker không giúp nhanh hơn ở các việc này.

## Quyết định cần Owner

| # | Việc | Cần trước | Khuyến nghị |
|---|---|---|---|
| 1 | Dùng Python 3 thư viện chuẩn để đọc báo cáo test (ADR-008) | W006-1 | Đồng ý; Bash đọc XML dễ sai |
| 2 | Janitor báo lỗi thay vì tự nhả khoá của run còn chạy (ADR-009) | W007-1 | Đồng ý; tự huỷ run cần thêm quyền Actions ghi |
| 3 | Điều khoản dùng gói thuê bao | W014-3 | Owner đọc điều khoản hiện hành |
| 4 | Model Boss và Worker trên OmniRoute | W009-1 | Dựa vào kết quả TASK-014 |
| 5 | Tiêu chí F-01 đến F-06 cho bản Full | W015-2 | Để sau khi có số liệu MVP |
| 6 | Bỏ hẳn `platform_ref`, chỉ dùng `job.workflow_sha` | Sau W002-5 | Cân nhắc nếu W002-3 chạy đúng: khi đó chỉ phải sửa SHA một chỗ |
