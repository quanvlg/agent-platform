# DELIVERY_PLAN — Kế hoạch giao việc cho MVP v2.1

Ngày 17/12/2026 · [Tiến độ thực tế](../PROGRESS.md) · [Thiết kế](DESIGN_v2.md) · [Tiêu chí nghiệm thu](PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21)

## 1. Business Analysis

Owner cần giao một issue nhỏ và quyết định merge dựa trên test, token và thời gian review. M2 hiện chỉ tạo patch rỗng (`.github/workflows/agent.yml:134–170`). Bảng dưới mô tả kết quả cần đạt.

| Yêu cầu | Đầu vào và hành động | Kết quả cần chứng minh |
|---|---|---|
| FR-01 | Owner gửi PR thử | AC-01 · CI và ruleset loại PR không đạt |
| FR-02 | Hai issue được gắn nhãn | AC-02 · Một run giữ khoá, run kia báo bận |
| FR-03 | SPEC và test tương ứng | AC-03 · Phân biệt lỗi assertion với lỗi môi trường |
| FR-04 | Mất finalize hoặc chạy lại | AC-04 · Không chồng khoá hoặc tạo PR trùng |
| FR-05 | Token và lịch sử gọi | AC-05 · Ghi đủ token, dừng sạch khi hết lượt, có số liệu đối soát |
| FR-06 | Owner gắn ai:plan | AC-06 · SPEC đã duyệt khớp nội dung issue |
| FR-07 | Owner gắn ai:build | AC-07 · PR code qua verify và CI, Owner merge |
| FR-08 | Đợt thử 10 issue S | AC-08 · Owner quyết định dựa trên token và thời gian tiết kiệm |

## 2. Feature Breakdown

Cột cuối là tiêu đề đề xuất. Chưa có số Issue được xác minh. Các task M0 dùng AC nội bộ. M5 và M6 nằm ngoài MVP.

| Task | Feature / FR / AC | Đầu ra và giới hạn | Milestone / Risk | Tiêu đề dự kiến |
|---|---|---|---|---|
| TASK-001 | Hỗ trợ M0 | Tài liệu, ADR và phân công | M0 / Low | Bootstrap và lập kế hoạch |
| TASK-004 | Hỗ trợ M0 | Hợp đồng SPEC, phục hồi, KPI | M0 / Low | Rà thiết kế v2.1 |
| TASK-005 | Hỗ trợ M0 | Trang tĩnh phân biệt M2 và MVP | M0 / Low | Review kiến trúc |
| TASK-002 | FR-01 / AC-01 | Ruleset và CI hai repo | M1 / Medium | Xác minh CI sản phẩm |
| TASK-003 | FR-02 / AC-02 | Chạy mô phỏng với App và tailnet | M2 / High | Xác minh khoá và vận hành |
| TASK-006 | FR-03 / AC-03 | Kỳ vọng approved và done trên bản tạm | M2.5 / Medium | Kiểm test theo từng AC |
| TASK-007 | FR-04 / AC-04 | Khoá, nhãn, đối chiếu PR khi thử lại | M2.5 / High | Phục hồi run và PR |
| TASK-008 | FR-05 / AC-05 | Token từng lần gọi, ledger và retry với model giả | M2.5 / High | Đo token và đối soát |
| TASK-009 | FR-06 / AC-06 | Boss và Critic, kiểm hash và cách ly | M3 / High | Tạo PR SPEC |
| TASK-010 | FR-07 / AC-07 | Worker, bản tạm và hai vòng tối đa | M4 / High | Build và verify cỡ S |
| TASK-011 | FR-07 / AC-07 | Đổi trạng thái có kiểm soát và nhả khoá | M4 / High | Publish PR code |
| TASK-012 | FR-08 / AC-08 | Báo cáo và quyết định sau 10 issue | M4 / Medium | Đánh giá MVP |

## 3. Execution Order

Đây là thứ tự nghiệm thu phần còn lại. Mã TASK-002 và TASK-003 đã có trước khi lập kế hoạch. Các việc M0 đã bắt đầu, chưa được tự đóng. TASK-005 hỗ trợ review, không chặn CI.

```mermaid
flowchart LR
  T1[TASK-001] --> T2[TASK-002]
  T4[TASK-004] --> T2
  T2 --> T3[TASK-003]
  T3 --> T6[TASK-006] --> T9[TASK-009]
  T3 --> T7[TASK-007] --> T9
  T3 --> T8[TASK-008] --> T9
  T9 --> T10[TASK-010] --> T11[TASK-011] --> T12[TASK-012]
```

Chọn File Ready có tiền nhiệm Done, đủ quyền và tài nguyên, theo P0 trước P1 rồi đợt và ID tăng dần. Hiện chưa có task Ready. Repo thử là `quanvlg/test_multi_agents` (public), cần chỉnh cho hợp mẫu trong TASK-002. Chưa giao agent song song vì M0 cùng cập nhật tài liệu, M2.5 cùng dùng repo thử và hợp đồng trạng thái. Trong đợt 4 thực hiện lần lượt 006, 007, 008. Mỗi task High cần duyệt kế hoạch trước khi sửa, bug hunt và reviewer độc lập theo QUALITY_GATES §2.

## 4. Available Resources

| Tài nguyên | Bằng chứng ngày 17/12/2026 | Phạm vi |
|---|---|---|
| Máy hiện tại | macOS arm64, Bash 3.2.57 qua uname và bash --version, Codex trong phiên này | Soạn tài liệu và kiểm thử local. Không suy ra quyền truy cập máy khác. |
| GitHub Actions | Cấu hình ubuntu-24.04 trong `.github/workflows/ci.yml:12–37` và `.github/workflows/agent.yml:110–176` | Runner dự kiến cho repo thử, chưa kiểm chứng tích hợp. Owner duyệt quyền và dữ liệu trước khi chạy. |
| Repo platform | `gh api`: `quanvlg/agent-platform` public, 0 ruleset, 0 environment, 0 biến. CI trên `main` (`095219d`) đỏ do job mẫu chưa cấu hình, PR #1 và #2 xanh | Cần đưa mã GĐ1–GĐ2 vào `main` trước khi áp ruleset. |
| Công cụ local | Có Git, jq, Node, npx, ShellCheck, gh, Docker. PATH thiếu actionlint và zizmor | Chạy hai công cụ thiếu qua Docker hoặc Owner cài thêm. |
| OmniRoute | M2 mới kiểm kết nối ở `.github/workflows/agent.yml:125–133` | Gateway miễn phí, không cần trần chi. Chờ Owner xác nhận endpoint và model được phép. Không ghi secret hoặc địa chỉ nội bộ vào Issue. |

## 5. Model Selection

Đề xuất dùng Codex thuộc ChatGPT để đọc repo, sửa theo diff và chạy test. Đây là phân công dự kiến cho người phát triển platform, tách biệt với Boss và Worker trong sản phẩm. Owner duyệt ngày 17/12/2026: dùng `gpt-6.2-sol`, reasoning `high` cho task High và `medium` cho task còn lại để tiết kiệm token. Claude review độc lập và bug hunt các task High. Ưu tiên khả năng phân tích đồng thời và quyền cho M2–M4. Nếu thiếu tài nguyên, dừng giao và báo Owner. Chỉ chọn Claude hoặc NVIDIA NIM thay thế Implementer khi đã xác nhận khả năng truy cập, quyền dữ liệu và chất lượng. Reviewer phải độc lập với Implementer khi task yêu cầu.

## 6. Task Assignment

| Task | Kind | Wave | Priority | Depends | Parallel | Máy / OS | Agent | AI | Model ID | Reasoning | Lý do / dự phòng |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TASK-001 | File | 1 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Cần đọc toàn repo |
| TASK-004 | File | 1 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Rà mâu thuẫn thiết kế |
| TASK-005 | File | 1 | P1 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Cần xem trực quan khi bàn giao |
| TASK-002 | File | 2 | P0 | TASK-001, TASK-004 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Owner thao tác GitHub, Codex rà kết quả |
| TASK-003 | File | 3 | P0 | TASK-002 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | High | Cần kiểm API thật và quyền App |
| TASK-006 | File | 4 | P0 | TASK-003 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Phân tích kết quả hai runner |
| TASK-007 | File | 4 | P0 | TASK-003 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | High | Cần repo thử độc quyền |
| TASK-008 | File | 4 | P0 | TASK-003 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | High | Không dùng key thật khi thử biên |
| TASK-009 | Draft | 5 | P0 | TASK-006, TASK-007, TASK-008 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | High | Tích hợp model sau phê duyệt |
| TASK-010 | Draft | 6 | P0 | TASK-009 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | High | Cần kiểm cách ly runner |
| TASK-011 | Draft | 7 | P0 | TASK-010 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | High | Cần kiểm quyền ghi trước khi mở PR |
| TASK-012 | Draft | 8 | P1 | TASK-011 | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Owner xác nhận thời gian thực tế |

## 7. Verification

Tham chiếu [ma trận kiểm thử](TEST_STRATEGY.md#3-test-design). Ghi kết quả thực tế trong Handoff. Kiểm thử với gh giả không xác nhận hành vi GitHub.

| Task | OS / runtime bắt buộc | Test và bằng chứng cần thu | Reviewer / điều kiện duyệt |
|---|---|---|---|
| TASK-001 | Bash trên macOS | Đối chiếu AC1–7, validator và diff | Owner |
| TASK-004 | Bash trên macOS | Đối chiếu AC1–3 với DESIGN và PROGRESS | Owner |
| TASK-005 | Trình duyệt trên macOS | Thử 9 nút ở hai chế độ và kiểm bản in | Owner |
| TASK-002 | macOS và GitHub Actions ubuntu-24.04 | AC-01 · 5 PR, thử thiếu duyệt, CI main, 10 ca acceptance | Reviewer độc lập và Owner |
| TASK-003 | macOS và GitHub Actions ubuntu-24.04 | AC-02 · 40 test AI, 8 ca thật, 3 giả định, bug hunt | Reviewer độc lập và Owner |
| TASK-006 | Linux, Vitest và pytest | AC-03 · Đỏ trước khi sửa, kiểm thiếu test và lỗi runner | Reviewer độc lập |
| TASK-007 | GitHub Actions ubuntu-24.04 | AC-04 · Thử đồng thời, TTL và lỗi sau mở PR giả lập | Reviewer độc lập và Owner |
| TASK-008 | Bash, jq và GitHub Actions ubuntu-24.04 | AC-05 · Tổng token kể cả retry, dừng khi hết lượt, khôi phục dòng thiếu | Reviewer độc lập và Owner |
| TASK-009 | GitHub Actions ubuntu-24.04 | AC-06 · 3–5 SPEC được duyệt, thử sửa issue và lỗi preflight | Reviewer độc lập và Owner |
| TASK-010 | GitHub Actions ubuntu-24.04 | AC-07 · Thử code sai, patch bị cấm và dừng sau 2 vòng | Reviewer độc lập và Owner |
| TASK-011 | GitHub Actions ubuntu-24.04 | AC-07 · Thử SHA lệch, AI tắt, PR trùng và PR đúng qua CI | Reviewer độc lập và Owner |
| TASK-012 | macOS và GitHub Actions ubuntu-24.04 | AC-08 · Đối soát KPI, mẫu số, token và revert 14 ngày | Reviewer độc lập và Owner |

## 8. Dispatch Prompts

Chưa có File Ready. Prompt dưới đây chỉ dùng sau khi gỡ chặn và cập nhật trạng thái. Khi chuyển Draft sang File, giữ ID, xác định phạm vi ghi và bổ sung prompt trước khi giao.

### TASK-002

Đọc CLAUDE.md, AGENTS.md, TASK-002 và §6–7. Chỉ tiếp tục khi TASK-001 và TASK-004 Done, Owner chốt R-01, repo thử, quyền và model. Dùng Codex trên macOS rà AC-01, chạy lệnh lint và Bats theo CLAUDE §2. Đối chiếu 5 PR thử và ruleset theo README trên ubuntu-24.04. Chỉ cập nhật Handoff TASK-002 và dòng tiến độ tương ứng. Dừng nếu thiếu quyền, CI sai kỳ vọng hoặc cần sửa workflow. Ghi bằng chứng cho reviewer độc lập.

### TASK-003

Đọc CLAUDE.md, AGENTS.md và TASK-003. Sau khi TASK-002 Done và Owner duyệt kế hoạch High, kiểm tra quyền App và môi trường đã được cấp. Dùng Codex trên macOS chạy Bats theo CLAUDE §2. Đối chiếu AC-02 với 8 kịch bản GĐ2 và 3 giả định trên runner ubuntu-24.04. Chỉ ghi kết quả trong ARCHITECTURE, Handoff TASK-003 và dòng tiến độ. Dừng khi thiếu phê duyệt, khoá bất thường hoặc cần thay quyền. Yêu cầu review độc lập và bug hunt trước khi đề nghị nghiệm thu.
