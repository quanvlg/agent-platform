# DELIVERY_PLAN — Kế hoạch giao việc v2.1

Ngày 22/12/2026 · [Tiến độ thực tế](../PROGRESS.md) · [Thiết kế](DESIGN_v2.md) · [Tiêu chí nghiệm thu](PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21)

`PROGRESS.md` giữ trạng thái chính thức. File này quy định thứ tự, phân công và bằng chứng. Nhìn tổng thể: [ROADMAP](ROADMAP.md). Người nhận việc đọc [WORKER_GUIDE](tasks/WORKER_GUIDE.md). TASK-015 đến 019 thuộc bản Full, ngoài MVP.

## 1. Business Analysis

Trên repo sản phẩm, Owner giao một issue nhỏ, duyệt bảng tiêu chí của SPEC rồi merge PR đã qua kiểm chứng. Code đã nối cả `ai:plan` và `ai:build` tới bước mở PR (`.github/workflows/agent.yml`), nhưng chưa chạy trên GitHub thật.

| Yêu cầu | Đầu vào và hành động | Kết quả cần chứng minh |
|---|---|---|
| FR-01 | Owner gửi PR thử | AC-01 · CI và ruleset chặn PR không đạt |
| FR-02 | Hai issue được gắn nhãn gần nhau | AC-02 · Một run giữ khoá, run kia báo bận |
| FR-03 | SPEC và test tương ứng | AC-03 · Phân biệt lỗi assertion với lỗi môi trường |
| FR-04 | Mất finalize hoặc chạy lại | AC-04 · Không chồng khoá, không tạo PR trùng |
| FR-05 | Lịch sử gọi model | AC-05 · Ghi đủ token, dừng sạch khi hết lượt |
| FR-06 | Owner gắn `ai:plan` | AC-06 · SPEC đã duyệt khớp nội dung issue |
| FR-07 | Owner gắn `ai:build` | AC-07 · PR code qua verify và CI, Owner merge |
| FR-08 | Đợt thử 10 issue S | AC-08 · Owner quyết định dựa trên số đo |

## 2. Feature Breakdown

Chưa có Issue nào được tạo; cột cuối là tiêu đề đề xuất.

| Task | Feature / FR / AC | Đầu ra và giới hạn | Milestone / Risk | Issue hoặc tiêu đề dự kiến |
|---|---|---|---|---|
| TASK-001 | Hỗ trợ M0 | Tài liệu, ADR và phân công | M0 / Low | Bootstrap và lập kế hoạch |
| TASK-002 | FR-01 / AC-01 | CI mẫu dùng npm, truyền đủ secret, kiểm SHA platform, dự án mẫu Python, ruleset hai repo, 5 PR thử | M1 / Medium | Xác minh CI sản phẩm |
| TASK-003 | FR-02 / AC-02 | Script kiểm cài đặt; chạy mô phỏng với App và tailnet thật | M2 / High | Xác minh khoá và vận hành |
| TASK-004 | Hỗ trợ M0 | Thiết kế v2.1, ADR-006, ADR-007 | M0 / Low | Rà thiết kế v2.1 |
| TASK-005 | Hỗ trợ M0 | Trang tĩnh phân biệt M2 và MVP; đã xoá sau khi duyệt | M0 / Low | Trang review kiến trúc |
| TASK-006 | FR-03 / AC-03 | Đọc JUnit từng test; chặn AC thiếu test, skip, lỗi import, không có test | M2.5 / Medium | Kiểm test theo từng AC |
| TASK-007 | FR-04 / AC-04 | Janitor, TTL hai vòng, một nhãn trạng thái, `pr.sh` | M2.5 / High | Phục hồi run và PR |
| TASK-008 | FR-05 / AC-05 | Token từng lần gọi, sổ cái không trùng, tìm dòng thiếu, dùng dữ liệu giả | M2.5 / High | Đo token và đối soát |
| TASK-009 | FR-06 / AC-06 | Gọi model cách ly, kiểm patch, mở PR SPEC | M3 / High | Tạo PR SPEC |
| TASK-010 | FR-07 / AC-07 | Worker viết code, verify cách ly, tối đa hai vòng | M4 / High | Build và verify cỡ S |
| TASK-011 | FR-07 / AC-07 | Kiểm patch build, đổi trạng thái SPEC, mở PR, nhả khoá | M4 / High | Publish PR code |
| TASK-012 | FR-08 / AC-08 | Script tính chỉ số, 10 issue, báo cáo và quyết định | M4 / Medium | Đánh giá MVP |
| TASK-014 | Hỗ trợ M2.5 / M3 | Prompt Boss và Worker, ba issue chạy tay, quyết định đi tiếp | M2 / Medium | Thử tay ba issue |
| TASK-015 | Full / F-01 | Phân tích số liệu, quyết định cho bốn phần | M5 / Low | Chọn phần Full |
| TASK-016 | Full / F-06 | Giới hạn cỡ M, timeout và TTL theo số đo | M6 / Medium | Issue cỡ M |
| TASK-017 | Full / F-04 | `review.yml` tư vấn, tách job giữ key và job ghi | M6 / High | Reviewer khác hãng |
| TASK-018 | Full / F-05 | Job tư vấn trong CI dùng chung | M6 / Medium | Mutation testing |
| TASK-019 | Full / F-02, F-03 | Môi trường chạy test cách ly giữa phiên model | M5 / High | run_checks |
| TASK-020 | Quy trình platform | Phân quyền hai tầng PR và báo cáo trước khi vào main | M1 / Low | Tài liệu vận hành |

## 3. Execution Order

```mermaid
flowchart LR
  M0[M0 xong] --> T2[002<br/>M1]
  T2 --> T3[003<br/>M2] & T14[014<br/>M2]
  T3 & T14 --> T6[006<br/>M2.5] & T7[007<br/>M2.5]
  T7 --> T8[008<br/>M2.5]
  T6 & T8 --> T9[009<br/>M3] --> T10[010<br/>M4] --> T11[011<br/>M4] --> T12[012<br/>M4]
  T12 --> T15[015 đến 019<br/>bản Full]
```

Owner duyệt ngày 22/12/2026: thêm đợt thử tay (TASK-014) trước M2.5 và cho phép nhiều worker. TASK-014 chạy cùng đợt với TASK-003. ID TASK-013 đã bỏ, không dùng lại.

**Việc của Owner, theo thứ tự cần đến**

| # | Việc | Mở khoá cho |
|---|---|---|
| 1 | Áp ruleset cho `agent-platform` (README "Cài đặt" GĐ1 bước 2) | TASK-002 |
| 2 | Xác nhận điều khoản gói thuê bao, chọn ba issue thử | TASK-014 |
| 3 | Tạo GitHub App, hai environment, Tailscale OAuth và URL kiểm tra OmniRoute (README GĐ1 bước 5, GĐ2) | TASK-003 |
| 4 | Chọn model, cấp key OmniRoute cho CI | TASK-009 |
| 5 | Duyệt kế hoạch của từng task High trước khi sửa code | TASK-003, TASK-007 đến TASK-011 |

**Quy tắc chọn việc:** giao theo gói (`W002-1`…) trong file task. Task phải `Ready` và mọi tiền nhiệm Done; gói phải có đủ gói cần trước. Ngoại lệ duy nhất: W011-1 làm được ngay khi TASK-009 Done. Các gói chạy song song khi không sửa trùng file. Repo thử mỗi lúc chỉ một người dùng. TASK-002 đang Ready. Bảng đợt song song: [ROADMAP](ROADMAP.md#chia-việc-cho-nhiều-worker).

## 4. Available Resources

| Máy / runner | OS / CPU / runtime / SDK | Agent và công cụ | Hệ AI / model ID | Giới hạn dữ liệu, chi phí | Nguồn và ngày xác minh |
|---|---|---|---|---|---|
| Máy hiện tại | macOS arm64, Bash 3.2.57, Node, npx, jq, gh | Codex, Claude Code. PATH thiếu ShellCheck, actionlint, zizmor; Docker đang tắt, nên lint dựa vào CI | ChatGPT / gpt-6.2-sol; Claude / claude-sonnet-5-6, claude-opus-5-6 | Không đọc secret | Lệnh trên máy, 2026-12-22. Model Codex theo quyết định ngày 2026-12-17, chưa gọi thử |
| CI của platform | GitHub Actions, ubuntu-24.04 | `ci-gate` xanh trên `main` tại `13da146` | N/A | Miễn phí với repo public; log công khai | API GitHub, 2026-12-22 |
| Repo thử `quanvlg/test_multi_agents` | TypeScript, npm, Node 26; không có Python | Ruleset `main-protection`, `main-review` đang bật. Có `.tool-versions`, `test:coverage`, environment `ai-agent` và `ai-publish`, biến `AI_ENABLED`. Còn thiếu: xem B-01 ở `PROGRESS.md` | N/A | Public | API GitHub, 2026-12-23, `main` tại `2d33716` |
| OmniRoute, Tailscale | Chưa kiểm | Workflow đã có bước kiểm kết nối và gọi model, chưa chạy thật (`.github/workflows/agent.yml`) | Chờ Owner chọn model cho Boss và Worker | Không ghi địa chỉ nội bộ vào Issue | Chưa xác minh |

## 5. Model Selection

**Phát triển platform** (Owner quyết định ngày 2026-12-22). Claude Code và Codex đều được tự nhận task Ready để viết code. Model review phải mạnh hơn model viết và chạy ở phiên riêng.

| Vai | Task Medium | Task High |
|---|---|---|
| Viết code (chọn một) | `claude-sonnet-5-6` hoặc `gpt-6.2-sol`, Medium | `claude-sonnet-5-6` hoặc `gpt-6.2-sol`, High |
| Review | `claude-opus-5-6`, Medium | `claude-opus-5-6`, High, kèm bug hunt |

- Nhận gói: ghi agent, model và reasoning vào Báo cáo của gói. Mỗi gói chỉ có một người viết. Khi cả task do một agent làm thì điền thêm vào §6.
- Gói mức Dễ có thể giao cho `claude-haiku-5-5` hoặc người mới; mức Vừa và Khó theo bảng trên.
- Mỗi task một phiên mới, ví dụ `claude --model claude-sonnet-5-6` rồi `/start-task TASK-002`. Không mở subagent chỉ để đổi model.
- Cùng một hướng thử hai lần vẫn lỗi thì dừng và giao cho agent còn lại. Không có model review mạnh hơn thì báo Owner, không tự duyệt.
- Skill và plugin: xem [RECOMMENDED](RECOMMENDED.md).

**Trong sản phẩm** (ADR-007): mỗi issue thường có 2 phiên model là Boss và Worker; vòng build thứ hai thêm một phiên. Spec critic và reviewer mặc định tắt. Việc script làm được thì không gọi model. Chọn model cụ thể ở TASK-009.

## 6. Task Assignment

| Task | Kind | Wave | Priority | Depends | Parallel | Máy / OS | Agent | AI | Model ID | Reasoning | Lý do / dự phòng |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TASK-001 | File | 1 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Done |
| TASK-002 | File | 2 | P0 | TASK-001, TASK-004 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Owner áp ruleset |
| TASK-003 | File | 3 | P0 | TASK-002 | Yes | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Cần App và tailnet thật |
| TASK-004 | File | 1 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Done; phần 22/12 do Claude Code làm |
| TASK-005 | File | 1 | P1 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Done |
| TASK-006 | File | 4 | P0 | TASK-003, TASK-014 | Yes | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Phần lớn kiểm được trên máy |
| TASK-007 | File | 4 | P0 | TASK-003, TASK-014 | Yes | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Gói cuối cần repo thử |
| TASK-008 | File | 5 | P0 | TASK-007 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Dùng dữ liệu giả, không dùng key thật |
| TASK-009 | File | 6 | P0 | TASK-006, TASK-008 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Lần đầu workflow gọi model thật |
| TASK-010 | File | 7 | P0 | TASK-009 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Cần kiểm cách ly runner |
| TASK-011 | File | 8 | P0 | TASK-010 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Có quyền ghi GitHub |
| TASK-012 | File | 9 | P1 | TASK-011 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Owner xác nhận thời gian thực tế |
| TASK-014 | File | 3 | P0 | TASK-002 | Yes | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Owner chọn issue và quyết định |
| TASK-015 | File | 10 | P2 | TASK-012 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Ngoài MVP |
| TASK-016 | File | 11 | P2 | TASK-015 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Ngoài MVP; chỉ làm khi được chọn |
| TASK-017 | File | 12 | P2 | TASK-016 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Ngoài MVP; chỉ làm khi được chọn |
| TASK-018 | File | 13 | P2 | TASK-017 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Ngoài MVP; chỉ làm khi được chọn |
| TASK-019 | File | 14 | P2 | TASK-018 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Ngoài MVP; rủi ro nhất, làm sau cùng |
| TASK-020 | File | 2 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | GPT-6 | TBD | Owner giao trực tiếp, chỉ sửa tài liệu |

## 7. Verification

Test với `gh` giả không chứng minh được hành vi thật của GitHub. Ghi kết quả vào Handoff. Dữ liệu cho từng AC: [ma trận kiểm thử](TEST_STRATEGY.md#3-test-design).

| Task | OS / runtime bắt buộc | Test và bằng chứng cần thu | Reviewer / điều kiện duyệt |
|---|---|---|---|
| TASK-001 | Bash trên macOS | Đối chiếu AC trong task, validator và diff | Owner |
| TASK-002 | macOS và GitHub Actions ubuntu-24.04 | AC-01 · URL 5 PR thử, PR đỏ bị chặn merge, CI `main` xanh, job Python xanh | Reviewer độc lập và Owner |
| TASK-003 | macOS và GitHub Actions ubuntu-24.04 | AC-02 · Test AI đạt, 8 ca thật, 3 giả định, bug hunt | Reviewer độc lập và Owner |
| TASK-004 | Bash trên macOS | Đối chiếu AC1–3 với DESIGN và PROGRESS | Owner duyệt ADR-006, ADR-007 |
| TASK-005 | Trình duyệt trên macOS | Thử 9 nút ở hai chế độ và kiểm bản in | Owner |
| TASK-006 | Linux, Vitest và pytest | AC-03 · Test tái hiện đỏ trước khi sửa; mọi ca ở CONTRACTS §3 cho cả hai công cụ | Reviewer độc lập |
| TASK-007 | GitHub Actions ubuntu-24.04 | AC-04 · Bats cho quá TTL; huỷ và chạy lại thật; một PR khi chạy lại | Reviewer độc lập và Owner |
| TASK-008 | GitHub Actions ubuntu-24.04 | AC-05 · Tổng token kể cả gọi lại, dừng khi hết lượt, bổ sung dòng thiếu một lần | Reviewer độc lập và Owner |
| TASK-009 | GitHub Actions ubuntu-24.04 | AC-06 · 3–5 SPEC được duyệt, sửa issue sau khi gắn nhãn, 4 ca tấn công, đếm phiên model | Reviewer độc lập và Owner |
| TASK-010 | GitHub Actions ubuntu-24.04 | AC-07 · 4 ca vòng lặp, 6 ca cách ly, dừng sau 2 vòng | Reviewer độc lập và Owner |
| TASK-011 | GitHub Actions ubuntu-24.04 | AC-07 · Sáu ca: PR đúng, SHA lệch, AI tắt, patch cấm, PR trùng, sau merge | Reviewer độc lập và Owner |
| TASK-012 | macOS và GitHub Actions ubuntu-24.04 | AC-08 · Đối soát chỉ số, mẫu số, token và revert 14 ngày | Reviewer độc lập và Owner |
| TASK-014 | macOS | Bảng kết quả ba issue, kết luận về điều khoản, quyết định của Owner | Reviewer độc lập và Owner |
| TASK-015 | macOS | Số liệu khớp báo cáo MVP; quyết định trong PROGRESS | Owner |
| TASK-016 | GitHub Actions ubuntu-24.04 | Ngưỡng biên, đợt thử issue M | Reviewer độc lập và Owner |
| TASK-017 | GitHub Actions ubuntu-24.04 | PR có lỗi gieo sẵn, prompt injection, tỷ lệ báo động giả | Reviewer độc lập và Owner |
| TASK-018 | GitHub Actions ubuntu-24.04 | Dự án mẫu có kết quả biết trước, thời gian CI | Reviewer độc lập và Owner |
| TASK-019 | GitHub Actions ubuntu-24.04 | Ca cách ly W010-4, so sánh trên cùng bộ issue | Reviewer độc lập và Owner |
| TASK-020 | macOS và GitHub Actions ubuntu-24.04 | Kiểm tra tiến độ, diff và báo cáo thử main…testing | Tự review tài liệu, CI xanh |

## 8. Dispatch Prompts

Chỉ giao gói khi task đã Ready và các gói cần trước đã xong. Nội dung chi tiết nằm trong file task; câu lệnh giao việc chỉ cần:

> Bạn nhận gói **W002-1**. Đọc `docs/tasks/WORKER_GUIDE.md`, rồi mục W002-1 trong `docs/tasks/TASK-002.md`. Chỉ sửa file trong "Được sửa". Làm đúng thứ tự bước, viết test trước khi gói yêu cầu. Kết quả khác mô tả thì dừng và báo. Xong thì điền Báo cáo và mở PR vào `testing`. Tự merge khi đạt AGENTS §5 rồi báo người điều phối.

Câu lệnh giao review, dùng phiên khác và model mạnh hơn:

> Review PR của gói **W002-1** theo `templates/REVIEW.md`. Đối chiếu từng bước và mục "Kiểm" của gói. Tự chạy lại test. Kiểm không có file ngoài "Được sửa". Không sửa code, không merge.

### TASK-020

Đối chiếu quy tắc PR của platform và kiểm thử báo cáo theo RUNBOOK §1. Không mở PR vào `main` trong task này.

### TASK-002

Giao trước W002-1 và W002-2, song song. Sau khi cả hai merge thì giao W002-3 và W002-4, rồi W002-5, W002-6.
