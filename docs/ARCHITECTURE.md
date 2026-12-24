# ARCHITECTURE — Verified System Design

## Status

- Status: Draft. Code đã nối `ai:plan` và `ai:build` tới bước mở PR. Workflow dùng chung **chưa chạy trên repo sản phẩm**.
- Test Bats dùng `gh`, `claude` giả; ShellCheck, actionlint và zizmor chạy trong CI. Hành vi thật của GitHub API chưa kiểm, xem [checklist](RUNBOOK.md#3-thử-trên-github-thật).

Mục nào chưa kiểm trên GitHub thì ghi rõ `Assumption`.

## Context and components

- Users/actors: Owner (người duy nhất); GitHub App của agent (ghi issue, ref, nhánh, PR); Claude Code gọi model qua OmniRoute (Boss, Worker).
- Runtime components: GitHub Actions trong repo sản phẩm, gọi reusable workflow của repo này, pin theo SHA.
- External systems: GitHub (Issues, Actions, Rulesets, OIDC), OmniRoute (cổng gọi model), Tailscale (tailnet riêng tới OmniRoute).
- Data stores: chỉ có git. Khoá nằm ở ref `refs/locks/ai`; sổ cái ở nhánh `ledger`, mỗi tháng một file `ledger/YYYY-MM.jsonl`.

```mermaid
graph TD
    Owner["Owner"] -->|"issue + nhãn ai:plan/ai:build"| Product["Repo sản phẩm<br/>caller workflows"]
    Product -->|"uses: …@SHA"| Platform["agent-platform<br/>agent.yml · janitor.yml · product-ci.yml"]
    Platform -->|"App token: ref khoá, nhãn, sổ cái"| GitHub["GitHub API"]
    Platform -->|"tailnet tag:ci"| Omni["OmniRoute"]
    Omni --> Models["Model các hãng"]
```

## Main workflow

`ai:plan` chạy một vòng. `ai:build` có vòng hai khi vòng một ra `fail_code`. Code đã nối đủ, chưa chạy trên GitHub thật.

```mermaid
sequenceDiagram
    actor Owner
    participant Gate as gate (ai-publish)
    participant Agent as agent_1, agent_2 (ai-agent)
    participant Verify as verify_1, verify_2 (không secret)
    participant Publish as publish (ai-publish)
    participant Fin as finalize (always)
    Owner->>Gate: gắn nhãn ai:plan hoặc ai:build
    Gate->>Gate: OIDC: platform_ref == job_workflow_sha
    Gate->>Gate: AI_ENABLED, quyền write, issue do OWNER viết, hash body
    Gate->>Gate: tạo refs/locks/ai (422 và đọc được khoá = bận → comment, gỡ nhãn)
    Gate->>Agent: ai:running
    Agent->>Agent: vào tailnet, preflight OmniRoute, kiểm AI_ENABLED, gọi model
    Agent->>Verify: artifact patch.diff, sha256 và base_sha qua output
    Verify->>Verify: check_patch.sh rồi verify.sh
    opt ai:build và vòng một ra fail_code
        Verify->>Agent: log vòng một
        Agent->>Verify: patch vòng hai, tính từ base_sha
    end
    Verify->>Publish: vòng đạt cuối cùng
    Publish->>Publish: AI_ENABLED, sha256, base_sha, check_patch.sh → nhánh ai/*, mở PR
    Publish->>Fin: số PR, hoặc mã lý do dừng
    Fin->>Fin: nhả khoá → ai:done / ai:failed → sổ cái
```

## Module boundaries

| Module | Responsibility | Public contract | Dependencies |
|---|---|---|---|
| `scripts/ai/lock.sh` | Khoá toàn cục bằng ref git | `acquire` / `inspect` / `release` / `release-stale`; mã thoát 0/1/2/3/4/5 ghi ở đầu file | `common.sh`, `gh`, `jq` |
| `scripts/ai/gate.sh` | Kiểm điều kiện, lấy khoá, đổi nhãn | env vào → `$GITHUB_OUTPUT`: `proceed`, `locked`, `mode`, `body_sha256` | `lock.sh` |
| `scripts/ai/finalize.sh` | Nhả khoá, gắn nhãn kết quả, ghi sổ cái | env `RESULT` ∈ success/failure/cancelled | `lock.sh`, `ledger.sh` |
| `scripts/ai/ledger.sh` | Thêm một dòng JSON vào sổ cái | `ledger.sh '<json>'`, thử lại tối đa 3 lần | contents API |
| `scripts/ai/janitor.sh` | Dọn khoá của run đã kết thúc và issue kẹt | không tham số | `lock.sh` |
| `scripts/ci/acceptance.sh` | Test chấp nhận theo `status:` của SPEC | `approved` → phải đỏ; `done` → phải xanh | vitest, pytest |
| `.github/workflows/agent.yml` | Vòng đời task (reusable) | inputs `platform_repository`, `platform_ref`, `ai_enabled`; địa chỉ OmniRoute là secret của `ai-agent` | các script trên |
| `.github/workflows/janitor.yml` | Dọn định kỳ (reusable) | inputs `platform_repository`, `platform_ref` | `janitor.sh` |
| `.github/workflows/product-ci.yml` | CI cho repo sản phẩm (reusable), job `ci-gate` | inputs `platform_*`, `diff_cover_threshold` | `.github/actions/setup` |
| `bootstrap/` | File chép sang repo sản phẩm; ruleset | `scripts/admin/bootstrap_product.sh`, `apply_ruleset.sh` | — |

## Data and state

- Source of truth: GitHub. Trạng thái task là nhãn của issue; khoá là ref.
- Persistent data: sổ cái (nhánh `ledger`); metadata khoá `{run_id, issue, mode, started_at, ttl}` nằm trong message của commit mà ref trỏ tới.
- Ephemeral state/cache: artifact `agent-output-1`, `agent-output-2`, `verify-log-1`, giữ 3 ngày.
- Retention/backup: sổ cái nằm trong git, không có backup riêng.
- State transitions: xem `DOMAIN.md`.

## Runtime and deployment

- Language/framework: bash (chạy được từ 3.2), `gh`, `jq`; YAML của GitHub Actions.
- Runtime/OS/container: `ubuntu-24.04` (GitHub-hosted).
- Environments: trong repo sản phẩm có hai environment. `ai-agent` giữ `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET`, `OMNIROUTE_CI_KEY`, `OMNIROUTE_HEALTH_URL` và `OMNIROUTE_BASE_URL`. `ai-publish` giữ `APP_CLIENT_ID` và `APP_PRIVATE_KEY`.
- Deployment method: tích hợp trên `testing`, duyệt đợt và merge vào `main` của platform theo [RUNBOOK §1](RUNBOOK.md), rồi thực hiện riêng việc bump SHA trong caller workflow của repo sản phẩm (Dependabot chỉ sửa SHA ở `uses`, phải sửa tay `platform_ref` cho khớp).
- Observability: log của Actions, comment trên issue, sổ cái.

## Failure handling

- External timeout/retry: preflight OmniRoute timeout 10 giây, không thử lại (thất bại nhanh). Sổ cái [thử ghi tối đa 3 lần](../scripts/ai/ledger.sh#L19-L38). Mọi job có `timeout-minutes`.
- Duplicate execution/idempotency: khoá nguyên tử (tạo ref trùng nhận 422). Caller lọc nhãn để `ai:running` không kích hoạt run mới.
- Recovery strategy: `finalize` chạy với `if: always()`, nhả khoá trước rồi mới đổi nhãn. `janitor` chạy mỗi 15 phút, dọn khoá của run đã kết thúc hoặc không còn; run còn chạy quá TTL (115 phút) thì giữ khoá và báo lỗi để Owner huỷ run. `janitor` cũng dọn issue kẹt ở `ai:running`.

## Migration and rollback

- Migration approach: không có dữ liệu cần migrate.
- Backup requirements: không có.
- Rollback procedure: khôi phục đồng thời SHA ở `uses` và `platform_ref` trong từng workflow bị ảnh hưởng của repo sản phẩm. Kiểm tra lại gate trên PR thử. Dừng khẩn cấp: làm theo [SECURITY](SECURITY.md#dừng-khẩn-cấp).
- Approval owner: Owner.

## Architecture decisions

| ID | Decision | Alternatives | Reason | Date/approver |
|---|---|---|---|---|
| ADR-001 | Script bằng bash + `gh` + `jq`, test bằng bats với `gh` giả | Python, JS action | Không cần cài thêm gì trên runner; logic chủ yếu là gọi API | 2026-12-08, Owner (duyệt phương án) |
| ADR-002 | Repo `agent-platform` riêng; repo sản phẩm gọi reusable workflow pin theo SHA, và đối chiếu SHA qua OIDC `job_workflow_sha` | Đặt mọi thứ trong repo sản phẩm | Agent không thể sửa script hay cấu hình của chính nó; một platform dùng được cho nhiều repo | 2026-12-08, Owner |
| ADR-003 | Khoá là ref `refs/locks/ai`; metadata nằm trong message của một commit không có parent | `concurrency:` của Actions; ref trỏ thẳng tới blob | `concurrency:` âm thầm huỷ run đang chờ. Không chắc API cho ref trỏ tới blob, còn commit thì chắc chắn được | 2026-12-08 Owner duyệt khoá bằng ref; chi tiết commit và quyền đọc Actions của janitor: 2026-12-22, Owner |
| ADR-004 | Test chấp nhận được kiểm theo `status:` của SPEC (`approved` phải đỏ, `done` phải xanh) | Bỏ qua test chấp nhận ở PR spec | PR spec mang test đỏ mà vẫn phải qua được `ci-gate`; và chặn test xanh sẵn (không kiểm được gì) | 2026-12-22, Owner |
| ADR-005 | Secret nằm trong environment của repo sản phẩm; job dùng chung khai báo `environment:`, và workflow gọi truyền **từng secret theo tên** | `secrets: inherit` (đưa cả secret cấp repo vào); không truyền | GitHub yêu cầu workflow gọi phải truyền, nếu không giá trị rỗng mà không báo lỗi ([tài liệu](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows)). `verify` không có environment nên không có secret | 2026-12-08, Owner; sửa cách truyền 2026-12-22, Owner. Mã sửa ở W002-2 |
| ADR-006 | Giữ v2.1 trên GitHub Actions làm kiến trúc duy nhất | Daemon Worker trên máy Mac, tách user giữ khoá và user chạy code (nhánh local `archive/mac-worker-design`) | v2.1 đã có mã và test. Mỗi vùng tin cậy là một máy ảo riêng, nên cách ly mạnh hơn hai user trên cùng máy và không cần `sudo`, daemon hay máy luôn bật. Đổi lại: phụ thuộc GitHub Actions và phải nối OmniRoute qua tailnet | 2026-12-22, Owner giao chọn bản tốt hơn |
| ADR-007 | Giảm số phiên model: Boss viết SPEC và test trong một phiên, script duyệt test, spec critic mặc định tắt | Critic cho mọi SPEC; Owner đọc mọi mã test | Việc script kiểm được thì không gọi model. Đổi lại: SPEC mơ hồ chỉ còn Owner phát hiện, nên Owner phải đọc kỹ bảng AC | 2026-12-22, Owner, gồm việc tắt critic |
| ADR-008 | Dùng Python 3, chỉ thư viện chuẩn, ở chỗ Bash không làm đúng được (ngoại lệ của ADR-001): đọc báo cáo JUnit; kiểm byte và Unicode trong `check_patch.sh`; lập bảng AC trong `publish.sh` | Bash đọc XML; thêm công cụ XML; báo cáo JSON riêng cho từng công cụ; kiểm Unicode bằng `grep`, `tr` | Vitest và pytest cùng xuất JUnit nên một bộ đọc là đủ; đọc XML bằng Bash dễ sai. Bash bỏ mất byte NUL và không so được đường dẫn theo casefold hay dạng Unicode | 2026-12-22, mở rộng cho byte và Unicode 2026-12-23; Supervisor chọn theo uỷ quyền của Owner |
| ADR-009 | Janitor không nhả khoá khi run còn chạy, kể cả quá TTL; chỉ báo lỗi để Owner huỷ run | Nhả theo TTL (hiện tại); tự huỷ run | Nhả theo TTL có thể tạo hai run chồng nhau. Tự huỷ cần thêm quyền Actions ghi. Mọi job có timeout nên run luôn tự kết thúc | 2026-12-22, Supervisor chọn theo uỷ quyền của Owner |
| ADR-010 | Luật của tailnet cho phép hết (allow-all), gồm cả `tag:ci`. OmniRoute vẫn đòi key, CI có key riêng. Hai địa chỉ OmniRoute vẫn là secret; tổng cộng 7 secret | ACL chỉ cho `tag:ci` tới cổng OmniRoute (thiết kế trước); bỏ luôn key OmniRoute | Không phải viết và giữ ACL chi tiết. Rủi ro đã chấp nhận: ai có OAuth client của Tailscale thì vào được mọi máy trong tailnet; job `agent` cũng tới được các máy đó. Giữ key vì OmniRoute yêu cầu, và nhờ đó vào được tailnet chưa đủ để gọi model, còn key của CI thu hồi riêng được. Không đổi: `verify` không có secret và không vào tailnet, model không có shell, environment chỉ cho nhánh `main` | 2026-12-23, Owner (phiên giám sát chuyển lời) |

Các quyết định khác Owner duyệt ngày 2026-12-22 cho bản Mac đã có sẵn trong v2.1: CI chỉ chạy test còn phạm vi patch kiểm ở `publish`; kết quả CI đọc từ check bắt buộc; bước cài dependency và giới hạn thời gian mỗi job. Hai quyết định không còn áp dụng: spec dạng JSON (v2.1 dùng `spec/<id>.md` có `status:`) và `typescript` để kiểm kiểu (platform viết bằng Bash).

## Open questions

- Assumption, kiểm ở GĐ2: GitHub App token tạo được ref ngoài `refs/heads` / `refs/tags` (`refs/locks/ai`). Nếu không được, dùng `LOCK_REF=heads/locks/ai` và thêm ruleset chặn push vào nhánh đó. Hiện chưa workflow nào truyền biến này: phải thêm cùng một giá trị vào env của bước gate và bước finalize trong `agent.yml`, và bước janitor trong `janitor.yml`. Thiếu một chỗ thì khoá không được nhả hoặc không được dọn.
- Assumption, kiểm ở W003-4: job dùng chung có `environment:` đọc được secret của environment khi workflow gọi truyền theo tên (ADR-005).
- Đã xác nhận trên GitHub ngày 2026-12-23 ([run](https://github.com/quanvlg/test_multi_agents/actions/runs/51227635547)): output đã ghi vào `$GITHUB_OUTPUT` vẫn được giữ khi job lỗi, nên `finalize` thấy được `locked=true`. Trường hợp job quá giờ hoặc bị huỷ chưa kiểm; khi đó `janitor` (chạy mỗi 15 phút) dọn sau khi run kết thúc.
