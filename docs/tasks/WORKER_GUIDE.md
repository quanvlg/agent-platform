# Hướng dẫn cho Worker

Dành cho người hoặc AI nhận một **gói việc** (ví dụ `W007-1`). Đọc hết trang này một lần, sau đó chỉ cần đọc gói được giao.

## 1. Dự án trong một phút

Trên repo sản phẩm, chủ dự án (Owner) gắn nhãn lên một issue GitHub. GitHub Actions gọi AI viết SPEC hoặc code, kiểm tra trên máy sạch rồi mở PR. Owner duyệt và merge.

- **Platform:** repo này, chứa workflow và script Bash dùng chung.
- **Repo sản phẩm:** repo có code thật, gọi workflow của platform. Repo thử là `quanvlg/test_multi_agents`.
- **Khoá:** ref git `refs/locks/ai`, bảo đảm mỗi lúc chỉ một task AI chạy.
- **Sổ cái:** file trên nhánh `ledger`, mỗi lần chạy một dòng JSON.
- **`gh` giả:** `tests/ai/fixtures/gh`, đóng vai GitHub khi chạy test trên máy.

Thuật ngữ khác: [DOMAIN](../DOMAIN.md#glossary). Định dạng file và mã thoát: [CONTRACTS](../CONTRACTS.md).

## 2. Nhận việc

1. Người điều phối giao cho bạn **một** gói. Không tự chọn thêm.
2. Kiểm mọi gói ở dòng "Cần xong trước" đã `Xong` và đã merge vào `testing`. Chưa xong thì dừng và báo.
3. Tạo nhánh từ `testing` mới nhất, đúng tên ghi trong gói:
   ```sh
   git fetch origin testing && git switch --no-track -c <tên-nhánh> origin/testing
   ```
   Nếu nhiều worker dùng chung một máy, mỗi người dùng một bản clone hoặc worktree riêng.
4. Đọc các file ở dòng "Đọc trước". Số dòng trong gói tính tại commit `c0612c6`; nếu đã lệch thì tìm theo nội dung.
5. **Lập kế hoạch trước khi code.** Gửi người điều phối 10 đến 20 dòng: file sẽ sửa, cách làm, test đỏ sẽ viết, cách kiểm chứng, rủi ro, chỗ chưa rõ. Chưa sửa file nào tới khi được duyệt. Phải lệch kế hoạch đáng kể thì báo trước. Áp dụng cho mọi mức, kể cả lượt sửa sau review.

## 3. Làm việc

1. **Viết test trước.** Chạy và thấy test đỏ đúng vì phần chưa làm. Gói nào không cần test thì có ghi.
2. Sửa ít nhất có thể để test xanh. Chỉ sửa file ở dòng "Được sửa".
3. Chạy test gần nhất trong lúc làm, rồi chạy toàn bộ trước khi nộp:
   ```sh
   LC_ALL=C npx --yes bats@1.13.0 tests/ai/lock.bats   # ví dụ một file
   bash scripts/check.sh                               # toàn bộ
   ```
   `SKIP shellcheck` nghĩa là máy chưa cài công cụ, **không phải là đạt**. CI sẽ chạy phần đó.
4. Commit theo mẫu `feat(ai): mô tả ngắn (TASK-007)`.

## 4. Nộp việc

1. Điền phần **Báo cáo** của gói trong file task, theo mẫu dưới.
2. Mở PR vào `testing`, tên có mã gói. Kiểm lại diff, báo cáo và review theo mức rủi ro. Chờ `ci-gate` xanh trên bản cuối rồi tự merge PR của mình theo [AGENTS §5](../../AGENTS.md). Nếu thiếu điều kiện, dừng và báo.
3. Kiểm CI sau merge trên `testing` và báo số PR, SHA, kết quả cho người điều phối. Họ đổi trạng thái gói; worker không sửa bảng trạng thái hay `PROGRESS.md`, để tránh xung đột.

```markdown
- Báo cáo W007-1 (ngày, người hoặc model):
  - Đã đổi: <file>
  - Test đỏ trước khi sửa: <tên test>
  - Đã chạy: <lệnh> → <kết quả>
  - Chưa chạy và lý do:
  - Điều bất thường hoặc cần quyết định:
```

## 5. Dừng và báo ngay khi

- Cần sửa file ngoài danh sách, hoặc hai cách hiểu cho kết quả khác nhau.
- Đã thử hai lần theo cùng một hướng mà vẫn lỗi.
- Kết quả thực tế khác "Kết quả đúng" trong gói.
- Cần quyền, secret, hoặc thao tác xoá. Không tự tìm cách vòng qua.

Báo gồm ba ý: đang làm bước nào, thấy gì (chép nguyên lỗi, bỏ thông tin nhạy cảm), đã thử gì. Dừng đúng lúc là làm tốt.

## 6. Không bao giờ

- Xoá, bỏ qua hoặc nới test để CI xanh. Test cũ sai thật thì báo; gói nào cho phép đổi test cũ sẽ ghi rõ.
- Ghi mật khẩu, khoá hay địa chỉ nội bộ vào file, log, issue hoặc PR. Repo là công khai.
- Tự mở PR vào `main`, merge PR ngoài quyền được giao, force-push, xoá nhánh của người khác, sửa thẳng `main` hay `testing`.
- Nói đã chạy khi chưa chạy.
- Đặt `${{ github.event.* }}` trong `run:`. Luôn đưa qua `env:`.

## 7. Bẫy hay gặp trong repo này

| Bẫy | Cách đúng |
|---|---|
| macOS dùng Bash 3.2 | Không dùng `mapfile`, `declare -A`, `${x,,}`, `**` |
| Trong Bats, dòng `! lệnh` không làm test đỏ | Dùng hàm như `lacks_label`, hoặc `run` rồi so `$status` |
| Với Bash 3.2, `[[ … ]]` sai ở giữa thân test Bats không làm test đỏ (CI dùng Bash 5 nên đỏ) | Thêm `\|\| return 1` sau `[[`, hoặc dùng `[ … ]`, `grep -q`, hàm |
| `gh` giả thoát 99 | Script gọi endpoint chưa mô phỏng. Thêm vào `fixtures/gh` nếu gói cho phép |
| `set -e` không dừng khi lệnh nằm trong `if` hoặc `\|\|` | Bắt mã thoát: `rc=0; lệnh \|\| rc=$?` |
| Action thiếu SHA | Ghim đủ 40 ký tự, kèm chú thích phiên bản |
| Secret rỗng mà không báo lỗi | Workflow gọi phải truyền từng secret theo tên |

## 8. Mức độ và người phù hợp

| Mức | Nghĩa là | Có thể giao cho |
|---|---|---|
| Dễ | Các bước đã chỉ rõ chỗ sửa | Người mới, `claude-haiku-5-5` |
| Vừa | Có hợp đồng và danh sách ca kiểm, phải tự viết code | `claude-sonnet-5-6`, `gpt-6.2-sol` |
| Khó | Liên quan bảo mật, đồng thời hoặc quyền ghi | Như mức Vừa nhưng reasoning High; kế hoạch được Owner duyệt trước |
| Owner | Cần quyền tài khoản hoặc quyết định | Chỉ Owner |

Review luôn do model mạnh hơn, ở phiên khác ([DELIVERY_PLAN §5](../DELIVERY_PLAN.md#5-model-selection)).

## 9. Dành cho người điều phối

- Duyệt kế hoạch của worker (§2 bước 5) trước khi cho code: đúng phạm vi gói, có test đỏ, không trùng file với gói đang chạy.
- Hai gói chỉ chạy song song khi "Được sửa" không trùng file và cả hai đã đủ điều kiện.
- **Repo thử chỉ một người dùng tại một thời điểm.** Gói có ghi "Dùng repo thử" phải xếp hàng.
- Sau mỗi PR merge: đổi trạng thái gói trong file task, rồi mới giao gói phụ thuộc.
- Task chuyển `In Review` khi mọi gói đã xong; `Done` khi mọi AC có bằng chứng và Owner đồng ý.
- Khi đủ một đợt, báo Boss Control lập báo cáo theo [RUNBOOK §1](../RUNBOOK.md). Hoàn thành gói cuối vẫn cần duyệt riêng để vào `main`.
- Câu lệnh giao việc mẫu nằm ở [DELIVERY_PLAN §8](../DELIVERY_PLAN.md#8-dispatch-prompts).
