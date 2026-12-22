# Đánh giá dự án và kế hoạch triển khai

Ngày 22/12/2026, tại commit `c0612c6`. Do Claude Code (`claude-opus-5-6`) viết; cùng agent này đã sửa một phần kế hoạch, nên đây không phải review độc lập.

Ký hiệu: **[Mã]** đọc trực tiếp từ mã · **[Tài liệu]** theo tài liệu chính thức, chưa chạy thật · **[Suy luận]** chưa có bằng chứng trực tiếp.

## Kết luận

- **Kiến trúc đáng giữ.** Ba vùng tin cậy và hai cổng người duyệt giải quyết đúng rủi ro chính của code do AI viết.
- **Thứ tự triển khai hợp lý về an toàn, nhưng trả lời quá muộn câu hỏi quan trọng nhất:** AI có viết được SPEC và code đủ tốt để tiết kiệm thời gian của bạn không? Hiện câu này chỉ có lời đáp từ TASK-009 trở đi.
- **Có một lỗi cấu hình gần như chắc chắn chặn TASK-003:** secret của environment chưa được truyền vào workflow dùng chung (V-01).
- **Khuyến nghị:** giữ kiến trúc, sửa năm điểm ở phần "Đề xuất", thêm một đợt thử tay nhỏ trước TASK-006.

## Điểm mạnh

| # | Điểm mạnh | Bằng chứng |
|---|---|---|
| 1 | Code do AI viết được thiết kế để không chạy trên máy có key hoặc quyền ghi | [Bảng ba vùng](../docs/DESIGN_v2.md#ba-vùng-tin-cậy); job `verify` không có environment và không có quyền ([agent.yml:146-150](../.github/workflows/agent.yml#L146-L150)) |
| 2 | Khoá nguyên tử, có hai đường nhả: `finalize` và `janitor` | [agent.yml:172-174](../.github/workflows/agent.yml#L172-L174), [janitor.sh:43-62](../scripts/ai/janitor.sh#L43-L62) |
| 3 | Gate kiểm quyền người gắn nhãn, tác giả issue và công tắc tắt trước khi lấy khoá | [gate.sh:36-49](../scripts/ai/gate.sh#L36-L49) |
| 4 | Test phải đỏ khi SPEC mới duyệt và xanh khi xong, nên chặn được test không kiểm gì | [acceptance.sh:88-94](../scripts/ci/acceptance.sh#L88-L94) |
| 5 | Có 56 test Bats chạy được trên máy và CI, action pin theo SHA, zizmor kiểm workflow | `scripts/check.sh`, [ci.yml](../.github/workflows/ci.yml) |
| 6 | Ít phụ thuộc: Bash, `gh`, `jq`; không có server riêng cho platform | ADR-001 |
| 7 | Phần chưa làm được ghi rõ là chưa làm | [PROGRESS](../PROGRESS.md) |

## Điểm yếu và rủi ro

| # | Mức | Vấn đề | Nguồn |
|---|---|---|---|
| V-01 | **Cao** | Workflow mẫu không truyền secret ([agent.yml mẫu](../bootstrap/product/.github/workflows/agent.yml), [janitor.yml mẫu](../bootstrap/product/.github/workflows/janitor.yml)). GitHub ghi rõ: caller vẫn phải truyền secret của environment, nếu không giá trị sẽ rỗng mà run không báo lỗi. ADR-005 đang ghi ngược lại | [Tài liệu] [GitHub: Reuse workflows](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows) |
| V-02 | **Cao** | Chưa có số liệu nào về chất lượng SPEC và code do AI viết. Đây là giả định nền của cả dự án | [Mã] job agent đang giả, [agent.yml:134-138](../.github/workflows/agent.yml#L134-L138) |
| V-03 | **Cao** | Chưa xác nhận điều khoản dùng gói thuê bao qua OmniRoute cho việc tự động. Nếu không được phép, phải đổi cách gọi model và chi phí thay đổi | [SECURITY](../docs/SECURITY.md) còn `[TBD]` |
| V-04 | **Cao** | Janitor nhả khoá khi quá 50 phút dù run có thể còn chạy, nên hai run có thể chồng nhau. Thiết kế yêu cầu xác nhận run đã dừng | [Mã] [janitor.sh:50-52](../scripts/ai/janitor.sh#L50-L52). TASK-007 đã nhận việc này |
| V-05 | Vừa | TTL không đủ cho hai vòng. Cộng timeout: 5 + 2 × (15 + 10) + 5 + 5 = 65 phút, trong khi TTL là 50 | [Mã] [agent.yml:44-46](../.github/workflows/agent.yml#L44-L46) |
| V-06 | Vừa | Script test chấp nhận coi mọi lỗi của Vitest là "đỏ hợp lệ", kể cả lỗi import; khi thiếu thư mục test thì bỏ qua | [Mã] [acceptance.sh:27-30](../scripts/ci/acceptance.sh#L27-L30), [66-72](../scripts/ci/acceptance.sh#L66-L72). TASK-006 đã nhận |
| V-07 | Vừa | Nâng phiên bản platform phải sửa SHA ở hai chỗ. Dependabot chỉ sửa `uses`, nên agent dừng ở gate, còn CI có thể chạy workflow mới với script cũ mà không báo | [Mã] chỉ [agent.yml:62-78](../.github/workflows/agent.yml#L62-L78) có bước đối chiếu; phần Dependabot là [Suy luận] |
| V-08 | Vừa | Chạy lại sau khi lỗi có thể để issue mang cả `ai:failed` và `ai:done`, vì gate và finalize không gỡ nhãn kết quả cũ. `ai:done` cũng không cho biết là xong SPEC hay xong code | [Mã] [gate.sh:72-73](../scripts/ai/gate.sh#L72-L73), [finalize.sh:32-35](../scripts/ai/finalize.sh#L32-L35) |
| V-09 | Vừa | Lịch của GitHub có thể trễ hoặc mất lượt khi tải cao, nhất là đầu giờ; repo public không hoạt động 60 ngày thì lịch bị tắt. Vì vậy "15 phút dọn một lần" không được bảo đảm | [Tài liệu] [GitHub: schedule](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule) |
| V-10 | Vừa | Hướng dẫn cài đặt chưa yêu cầu giới hạn environment chỉ cho nhánh `main` | [Mã] README "Cài đặt" GĐ2 |
| V-11 | Vừa | Repo thử chỉ có TypeScript, trong khi AC-03 cần cả Vitest và pytest | [DELIVERY_PLAN §4](../docs/DELIVERY_PLAN.md#4-available-resources) |
| V-12 | Thấp | Nhiều tài liệu và quy trình so với một người dùng | [Suy luận] |

## Độ khó khi setup và vận hành

"Khó" nghĩa là phải khớp nhiều hệ thống và lỗi khó nhận ra, không phải tốn nhiều thao tác.

| Việc | Bản | Mức | Vì sao và cách giảm khó |
|---|---|---|---|
| Chép mẫu vào repo sản phẩm | Cả hai | Dễ | Có script; file đã tồn tại được giữ nguyên nên phải đối chiếu tay |
| CI dùng chung chạy xanh | Cả hai | Vừa | Repo phải có đủ `format:check`, `lint`, `typecheck`, `test:coverage` và lockfile |
| Ruleset | Cả hai | Dễ | Có script. Chỉ áp sau khi check đã xanh, nếu không mọi PR bị kẹt |
| GitHub App và environment | Cả hai | **Khó** | Nhiều quyền và secret; secret rỗng không báo lỗi. Nên đặt `required: true` và có script kiểm sau cài đặt |
| Tailscale và OmniRoute | Cả hai | **Khó** | ACL, tag, OAuth và máy chạy OmniRoute phải khớp nhau; máy đó phải bật khi có task |
| Giao việc hằng ngày | Cả hai | Dễ | Viết issue, gắn nhãn, duyệt hai PR |
| Xử lý sự cố | MVP | Vừa | Phải biết đọc run, ref khoá và sổ cái |
| Nâng phiên bản platform | Cả hai | Vừa | Sửa SHA hai chỗ trong từng workflow (V-07) |
| Đối soát sổ cái hằng tuần | MVP | Vừa | Làm tay trong đợt thử |
| `run_checks` | Full | **Khó** | Phải cách ly nơi chạy code khỏi máy giữ key ngay giữa phiên model |
| Reviewer khác hãng | Full | Vừa | Thêm key, prompt và cách đo báo động giả |
| Mutation testing | Full | Vừa | Chạy lâu, cần chọn ngưỡng và xử lý mutation tương đương |

## Kế hoạch triển khai đã hợp lý chưa

| Mốc | Nhận xét |
|---|---|
| M1 · TASK-002 | Hợp lý. Có giá trị ngay cả khi phần AI không làm tiếp, vì repo có CI và ruleset chuẩn |
| M2 · TASK-003 | Hợp lý, nhưng phải sửa V-01 trước, nếu không sẽ lỗi ngay ở gate |
| M2.5 · TASK-006 đến 008 | Đúng về an toàn. Tuy vậy đây là ba task xây hạ tầng khi chưa biết AI có viết tốt không |
| M3 · TASK-009 | Đúng vị trí. V-03 phải có câu trả lời trước đó |
| M4 · TASK-010 đến 012 | Hợp lý. Mốc này không đóng sớm được: chỉ số revert cần chờ đủ 14 ngày sau lần merge cuối |
| M5, M6 | Đúng khi để ngoài MVP và chỉ làm khi số liệu cho thấy cần |

Chỉ làm một task mỗi lúc là hợp lý với một Owner và một repo thử.

## Đề xuất, đã duyệt ngày 22/12/2026

Đã đưa vào [DELIVERY_PLAN](../docs/DELIVERY_PLAN.md) và các file task. Thứ tự thực tế: TASK-014 chạy cùng đợt với TASK-003, đều xong trước TASK-006.

1. **Sửa V-01 trong TASK-002**, khi đang sửa mẫu: caller truyền từng secret theo tên, workflow dùng chung đặt `required: true`, và sửa ADR-005. Không dùng `secrets: inherit` vì sẽ đưa cả secret cấp repo vào.
2. **Thêm đợt thử tay sau TASK-002:** chạy Boss và Worker trên máy bạn với 2–3 issue thật ở repo thử, dùng đúng mẫu SPEC và bộ tool dự kiến (không có Bash), rồi chạy test bằng tay. Ghi số lần sửa, thời gian của bạn và token. Kết quả kém thì chỉnh prompt hoặc dừng, trước khi xây TASK-006 đến 008. Đây là tín hiệu sớm, không thay cho 10 issue của AC-08.
3. **Trả lời V-03 trước đợt thử tay**, thay vì trước TASK-009.
4. **Bổ sung vào phạm vi task có sẵn:** TTL cho hai vòng (V-05) và nhãn kết quả (V-08) vào TASK-007; giới hạn environment theo nhánh (V-10) và lệch lịch khỏi đầu giờ (V-09) vào TASK-003; kiểm SHA trong CI dùng chung (V-07) vào TASK-002.
5. **Chốt V-11:** dùng dự án mẫu Python nhỏ trong test của platform để đạt AC-03, hoặc hoãn Python khỏi MVP. Khuyến nghị cách đầu vì không cần thêm repo.

Xem [lộ trình](../docs/ROADMAP.md).
