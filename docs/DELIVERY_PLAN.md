# DELIVERY_PLAN — Kế hoạch giao việc cho MVP v2.1

Ngày 22/12/2026 · [Tiến độ thực tế](../PROGRESS.md) · [Thiết kế](DESIGN_v2.md) · [Tiêu chí nghiệm thu](PROJECT.md#tiêu-chí-nghiệm-thu-mvp-v21)

`PROGRESS.md` giữ trạng thái chính thức. File này quy định thứ tự, phân công và bằng chứng. M5 và M6 nằm ngoài MVP.

## 1. Business Analysis

Owner giao một issue nhỏ, duyệt bảng tiêu chí của SPEC rồi merge PR đã qua kiểm chứng. Hiện workflow mới chạy mô phỏng: patch rỗng, chưa gọi model, chưa mở PR (`.github/workflows/agent.yml:134-170`).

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
| TASK-002 | FR-01 / AC-01 | CI mẫu chuyển từ pnpm sang npm, repo thử dùng CI chung, ruleset hai repo, 5 PR thử | M1 / Medium | Xác minh CI sản phẩm |
| TASK-003 | FR-02 / AC-02 | Chạy mô phỏng với App và tailnet thật | M2 / High | Xác minh khoá và vận hành |
| TASK-004 | Hỗ trợ M0 | Thiết kế v2.1, ADR-006, ADR-007 | M0 / Low | Rà thiết kế v2.1 |
| TASK-005 | Hỗ trợ M0 | Trang tĩnh phân biệt M2 và MVP | M0 / Low | Trang review kiến trúc |
| TASK-006 | FR-03 / AC-03 | Đọc kết quả từng test; chặn AC thiếu test, skip, lỗi import, không tìm thấy test | M2.5 / Medium | Kiểm test theo từng AC |
| TASK-007 | FR-04 / AC-04 | Khoá, nhãn, đối chiếu PR khi thử lại | M2.5 / High | Phục hồi run và PR |
| TASK-008 | FR-05 / AC-05 | Token từng lần gọi, sổ cái, retry với model giả | M2.5 / High | Đo token và đối soát |
| TASK-009 | FR-06 / AC-06 | Boss viết SPEC và test trong một phiên, script kiểm test, mở PR SPEC | M3 / High | Tạo PR SPEC |
| TASK-010 | FR-07 / AC-07 | Worker viết code, verify cách ly, tối đa hai vòng | M4 / High | Build và verify cỡ S |
| TASK-011 | FR-07 / AC-07 | Kiểm patch, đổi trạng thái SPEC, mở PR, nhả khoá | M4 / High | Publish PR code |
| TASK-012 | FR-08 / AC-08 | Báo cáo và quyết định sau 10 issue | M4 / Medium | Đánh giá MVP |

## 3. Execution Order

```mermaid
flowchart LR
  M0[TASK-001, 004, 005<br/>M0, chờ Owner duyệt] --> T2[TASK-002<br/>M1] --> T3[TASK-003<br/>M2]
  T3 --> T6[TASK-006<br/>M2.5] --> T7[TASK-007<br/>M2.5] --> T8[TASK-008<br/>M2.5]
  T8 --> T9[TASK-009<br/>M3] --> T10[TASK-010<br/>M4] --> T11[TASK-011<br/>M4] --> T12[TASK-012<br/>M4]
```

Làm lần lượt theo số task. TASK-001, 004 và 005 đã làm xong phần việc, chỉ còn Owner duyệt chung một lần, nên không chen vào giữa. Giữ nguyên ID vì nhánh, commit và PR đang dùng.

**Việc của Owner, theo thứ tự cần đến**

| # | Việc | Mở khoá cho |
|---|---|---|
| 1 | Review và merge PR từ `docs/TASK-004-token-saving`. PR này đã gồm PR #3 và #4 | TASK-002 |
| 2 | Áp ruleset cho `agent-platform` (README "Cài đặt" GĐ1 bước 2) | TASK-002 |
| 3 | Tạo GitHub App, hai environment, Tailscale OAuth và URL kiểm tra OmniRoute (README GĐ1 bước 5, GĐ2) | TASK-003 |
| 4 | Duyệt kế hoạch của từng task High trước khi sửa code | TASK-003, TASK-007 đến TASK-011 |

**Quy tắc chọn việc:** chọn task Ready có số nhỏ nhất và mọi tiền nhiệm Done. Mỗi lúc chỉ làm một task vì các task dùng chung repo thử và SHA platform. Hiện chưa có task Ready.

## 4. Available Resources

| Máy / runner | OS / CPU / runtime / SDK | Agent và công cụ | Hệ AI / model ID | Giới hạn dữ liệu, chi phí | Nguồn và ngày xác minh |
|---|---|---|---|---|---|
| Máy hiện tại | macOS arm64, Bash 3.2.57, Node, npx, jq, gh | Codex, Claude Code. PATH thiếu ShellCheck, actionlint, zizmor; Docker đang tắt, nên lint dựa vào CI | ChatGPT / gpt-6.2-sol; Claude / claude-sonnet-5-6, claude-opus-5-6 | Không đọc secret | Lệnh trên máy, 2026-12-22. Model Codex theo quyết định ngày 2026-12-17, chưa gọi thử |
| CI của platform | GitHub Actions, ubuntu-24.04 | `ci-gate` xanh trên `main` tại `13da146` | N/A | Miễn phí với repo public; log công khai | API GitHub, 2026-12-22 |
| Repo thử `quanvlg/test_multi_agents` | TypeScript, npm, Node 26; không có Python | Ruleset tạm với `e2-verify`. Chưa có `.tool-versions`, `test:coverage`, environment hay biến repo | N/A | Public | API GitHub, 2026-12-22 |
| OmniRoute, Tailscale | Chưa kiểm | Workflow mới kiểm kết nối (`.github/workflows/agent.yml:125-133`) | Chờ Owner chọn model cho Boss và Worker | Không ghi địa chỉ nội bộ vào Issue | Chưa xác minh |

## 5. Model Selection

**Phát triển platform** (Owner quyết định ngày 2026-12-22). Claude Code và Codex đều được tự nhận task Ready để viết code. Model review phải mạnh hơn model viết và chạy ở phiên riêng.

| Vai | Task Medium | Task High |
|---|---|---|
| Viết code (chọn một) | `claude-sonnet-5-6` hoặc `gpt-6.2-sol`, Medium | `claude-sonnet-5-6` hoặc `gpt-6.2-sol`, High |
| Review | `claude-opus-5-6`, Medium | `claude-opus-5-6`, High, kèm bug hunt |

- Nhận task: ghi agent, model và reasoning vào file task và §6, rồi mới sửa code. Một task chỉ có một agent viết.
- Mỗi task một phiên mới, ví dụ `claude --model claude-sonnet-5-6` rồi `/start-task TASK-002`. Không mở subagent chỉ để đổi model.
- Cùng một hướng thử hai lần vẫn lỗi thì dừng và giao cho agent còn lại. Không có model review mạnh hơn thì báo Owner, không tự duyệt.
- Skill và plugin: xem [RECOMMENDED](RECOMMENDED.md).

**Trong sản phẩm** (ADR-007): mỗi issue thường có 2 phiên model là Boss và Worker; vòng build thứ hai thêm một phiên. Spec critic và reviewer mặc định tắt. Việc script làm được thì không gọi model. Chọn model cụ thể ở TASK-009.

## 6. Task Assignment

| Task | Kind | Wave | Priority | Depends | Parallel | Máy / OS | Agent | AI | Model ID | Reasoning | Lý do / dự phòng |
|---|---|---|---|---|---|---|---|---|---|---|---|
| TASK-001 | File | 1 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Chỉ còn chờ Owner duyệt |
| TASK-002 | File | 2 | P0 | TASK-001, TASK-004 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Owner thao tác quyền GitHub |
| TASK-003 | File | 3 | P0 | TASK-002 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Cần App và tailnet thật |
| TASK-004 | File | 1 | P0 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Chỉ còn chờ Owner duyệt; phần 22/12 do Claude Code làm |
| TASK-005 | File | 1 | P1 | - | No | Máy hiện tại / macOS | Codex | ChatGPT | gpt-6.2-sol | Medium | Không chặn task khác |
| TASK-006 | File | 4 | P0 | TASK-003 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Có thể kiểm phần lớn trên máy |
| TASK-007 | File | 5 | P0 | TASK-006 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Cần repo thử độc quyền |
| TASK-008 | File | 6 | P0 | TASK-007 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Dùng model giả, không dùng key thật |
| TASK-009 | Draft | 7 | P0 | TASK-008 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Lần đầu gọi model thật |
| TASK-010 | Draft | 8 | P0 | TASK-009 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Cần kiểm cách ly runner |
| TASK-011 | Draft | 9 | P0 | TASK-010 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | High | Có quyền ghi GitHub |
| TASK-012 | Draft | 10 | P1 | TASK-011 | No | Máy hiện tại / macOS | Claude Code hoặc Codex | TBD | Theo §5 | Medium | Tổng hợp số liệu; Owner xác nhận thời gian thực tế |

## 7. Verification

Test với `gh` giả không chứng minh được hành vi thật của GitHub. Ghi kết quả vào Handoff. Dữ liệu cho từng AC: [ma trận kiểm thử](TEST_STRATEGY.md#3-test-design).

| Task | OS / runtime bắt buộc | Test và bằng chứng cần thu | Reviewer / điều kiện duyệt |
|---|---|---|---|
| TASK-001 | Bash trên macOS | Đối chiếu AC trong task, validator và diff | Owner |
| TASK-002 | macOS và GitHub Actions ubuntu-24.04 | AC-01 · URL 5 PR thử, PR thiếu duyệt bị chặn, CI `main` xanh, 10 ca acceptance, dự án mẫu npm | Reviewer độc lập và Owner |
| TASK-003 | macOS và GitHub Actions ubuntu-24.04 | AC-02 · 40 test AI, 8 ca thật, 3 giả định, bug hunt | Reviewer độc lập và Owner |
| TASK-004 | Bash trên macOS | Đối chiếu AC1–3 với DESIGN và PROGRESS | Owner duyệt ADR-006, ADR-007 |
| TASK-005 | Trình duyệt trên macOS | Thử 9 nút ở hai chế độ và kiểm bản in | Owner |
| TASK-006 | Linux, Vitest và pytest | AC-03 · Test tái hiện đỏ trước khi sửa; ca thiếu test, skip, lỗi import và "No test files found" đều bị chặn | Reviewer độc lập |
| TASK-007 | GitHub Actions ubuntu-24.04 | AC-04 · Thử đồng thời, quá TTL và lỗi sau khi mở PR giả lập | Reviewer độc lập và Owner |
| TASK-008 | GitHub Actions ubuntu-24.04 | AC-05 · Tổng token kể cả retry, dừng khi hết lượt, khôi phục dòng thiếu | Reviewer độc lập và Owner |
| TASK-009 | GitHub Actions ubuntu-24.04 | AC-06 · 3–5 SPEC được duyệt, sửa issue sau khi gắn nhãn, đếm số phiên model | Reviewer độc lập và Owner |
| TASK-010 | GitHub Actions ubuntu-24.04 | AC-07 · Code sai, patch bị cấm, dừng sau 2 vòng, job verify không có secret | Reviewer độc lập và Owner |
| TASK-011 | GitHub Actions ubuntu-24.04 | AC-07 · SHA lệch, AI tắt giữa run, PR trùng, PR đúng qua CI | Reviewer độc lập và Owner |
| TASK-012 | macOS và GitHub Actions ubuntu-24.04 | AC-08 · Đối soát chỉ số, mẫu số, token và revert 14 ngày | Reviewer độc lập và Owner |

## 8. Dispatch Prompts

Chưa có task Ready. Chỉ giao khi tiền nhiệm đã Done và task đã chuyển Ready. Mọi prompt đều kèm phần chung:

> Đọc CLAUDE.md, AGENTS.md, file task và DELIVERY_PLAN §6–7. Chỉ sửa trong phạm vi ghi. Task High: trình kế hoạch và chờ Owner duyệt trước khi sửa. Chạy lệnh ở CLAUDE §2. Điền Handoff và cập nhật đúng dòng của task trong PROGRESS. Dừng và báo Owner khi thiếu quyền, kết quả trái kỳ vọng hoặc cần sửa ngoài phạm vi. Không merge, không nới test.

### TASK-002

Bước 1: thay pnpm bằng npm trong action setup (`npm ci --ignore-scripts`, đọc `package-lock.json`), `product-ci.yml`, lệnh Vitest mặc định của `acceptance.sh` và `bootstrap/product/`. Thiếu lockfile thì báo lỗi. Bước 2: chuẩn bị PR đưa CI dùng chung vào `quanvlg/test_multi_agents` gồm `.tool-versions`, `test:coverage` và workflow gọi platform. Giữ `e2-verify` cho tới khi `ci / ci-gate` xanh trên một PR, rồi Owner chạy `apply_ruleset.sh`. Bước 3: chạy 5 PR thử theo README. Phạm vi ghi: `.github/actions/setup/`, `product-ci.yml`, `scripts/ci/`, `tests/ci/`, `bootstrap/product/`, nhánh riêng trên repo thử, Handoff TASK-002.

### TASK-003

Xác nhận quyền App và hai environment đã có. Chạy 8 kịch bản GĐ2 trong README và kiểm 3 giả định trong ARCHITECTURE. Yêu cầu review độc lập và bug hunt trước khi đề nghị nghiệm thu. Phạm vi ghi: ARCHITECTURE, Handoff TASK-003.

### TASK-006

Viết test tái hiện trước. `scripts/ci/acceptance.sh:69-75` hiện coi mọi mã lỗi của Vitest là "đỏ hợp lệ", kể cả lỗi import hay không tìm thấy test. Chuyển sang đọc báo cáo từng test và đối chiếu hai chiều với AC trong SPEC. Phạm vi ghi: `scripts/ci/`, `tests/ci/`, mẫu SPEC.
