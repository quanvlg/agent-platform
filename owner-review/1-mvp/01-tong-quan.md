# MVP · Tổng quan

> Trạng thái mục tiêu khi hết M4. **Đã có mã:** CI dùng chung, gate, khoá, finalize, janitor, sổ cái cơ bản. **Chưa có:** gọi model, verify thật, kiểm patch, mở PR. Chưa phần nào chạy trên repo sản phẩm.

## Hệ thống làm gì

Bạn viết một issue nhỏ và gắn nhãn. AI viết bản mô tả yêu cầu (SPEC) kèm test để bạn duyệt. Sau khi bạn duyệt, AI viết code, hệ thống kiểm tra trên máy sạch rồi mở PR. Bạn review và merge.

```mermaid
flowchart LR
  I[Bạn viết issue] -->|ai:plan| B[Boss viết<br/>SPEC và test]
  B --> V1[verify<br/>test phải đỏ] --> P1[PR SPEC]
  P1 -->|Bạn duyệt, merge| L[Gắn ai:build]
  L --> W[Worker viết code] --> V2[verify<br/>test phải xanh]
  V2 -->|Lỗi, còn lượt| W
  V2 -->|Đạt| P2[PR code] -->|Bạn duyệt, merge| M[main]
```

## Ai làm gì

| Vai | Việc | Không được làm |
|---|---|---|
| Bạn (Owner) | Viết issue, duyệt SPEC, review và merge PR | |
| Boss (model mạnh) | Viết SPEC, bảng tiêu chí và test chấp nhận | Sửa code sản phẩm |
| Worker (model tầm trung) | Viết code và test bổ sung | Sửa SPEC, sửa test đã khoá, chạy lệnh |
| Script của platform | Khoá, kiểm patch, chạy test, mở PR, ghi sổ cái | Merge |

## Ba vùng tin cậy

| Vùng | Có | Không có |
|---|---|---|
| `agent` | Khoá Tailscale, đường tới OmniRoute | Quyền ghi GitHub; không chạy code vừa viết |
| `verify` | Repo và patch, chạy test | Secret, tailnet, quyền ghi |
| `publish` | Quyền mở PR | Không chạy code của AI; patch chỉ là dữ liệu |

Mỗi vùng là một máy ảo riêng của GitHub, xoá sau khi xong.

## Giới hạn cố ý

- Issue cỡ S: tối đa 5 file, 150 dòng, 3 tiêu chí, một module.
- Mỗi repo chạy một task tại một thời điểm; tối đa hai vòng viết và kiểm.
- Chỉ nhận issue do chủ repo viết, và nhãn do người có quyền write gắn.
- Repo phải public; log và artifact ai cũng xem được.
- Không tự merge, không tự deploy, không sửa workflow, lockfile hay cấu hình nhạy cảm.

## Thành phần

| Nơi | Chứa gì |
|---|---|
| Repo `agent-platform` | Workflow dùng chung, script, mẫu cài đặt |
| Repo sản phẩm | Code của bạn, ba workflow gọi platform theo SHA, SPEC và test |
| Nhánh `ledger` | Mỗi lần chạy một dòng số liệu |
| OmniRoute | Cổng gọi model, nằm trong tailnet của bạn |

Chi tiết kỹ thuật: [DESIGN_v2](../../docs/DESIGN_v2.md), [ARCHITECTURE](../../docs/ARCHITECTURE.md).
