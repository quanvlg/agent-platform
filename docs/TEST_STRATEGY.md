# TEST_STRATEGY — Verification Plan

## 1. Objectives

Kiểm chứng hành vi và rủi ro của sản phẩm; không chạy test chỉ để có con số coverage.

## 2. Test layers

| Layer | Purpose | Use when |
|---|---|---|
| Static checks | Format, lint, type, static analysis | Tooling hỗ trợ |
| Unit | Logic nhỏ, deterministic | Có business logic/algorithm |
| Integration | Database, filesystem, API/client boundaries | Có tích hợp thật |
| Contract | Request/response/schema compatibility | Có API hoặc message contract |
| End-to-end | Luồng người dùng xuyên hệ thống | Luồng cốt lõi cần chứng minh |
| Smoke | Kiểm tra nhanh sau deploy | Có môi trường triển khai |

Không cần tạo mọi tầng nếu dự án không có nhu cầu tương ứng.

## 3. Test design

Mỗi tính năng/lỗi quan trọng cần xác định:
- Happy path.
- Validation/failure path.
- Boundary values.
- Duplicate/retry/concurrency nếu có liên quan.
- Regression test cho lỗi đã sửa.

**Bug → test đỏ trước:** viết test tái hiện lỗi, chạy để thấy test **fail đúng vì lỗi đó**, rồi mới sửa code. Sau khi sửa, test đó phải xanh. Nếu không tái hiện được bằng test, ghi rõ lý do trong task file và trình cách kiểm chứng thay thế.

Test phải kiểm tra observable behavior, không khóa chặt implementation detail không cần thiết.

### Ma trận kiểm chứng MVP v2.1

Dùng repo thử tách biệt và dữ liệu giả trước tích hợp thật. Các ca dưới đây là yêu cầu nghiệm thu. Kết quả đã chạy nằm trong Handoff từng task.

| AC | Task | Dữ liệu và môi trường | Bằng chứng đạt |
|---|---|---|---|
| AC-01 | TASK-002 | 5 PR theo README trên GitHub và PR thiếu duyệt | URL check từng PR, merge bị chặn đúng trường hợp, main xanh |
| AC-02 | TASK-003 | Bats với gh giả rồi 8 ca GĐ2 trên GitHub | Đối chiếu ref, nhãn, ledger và 3 giả định trong ARCHITECTURE |
| AC-03 | TASK-006 | Vitest và pytest trong repo thử, AC thiếu, skip, lỗi import, assertion sai và đúng | Báo cáo từng test chứng minh chỉ đỏ hợp lệ qua approved, chỉ xanh đủ qua done |
| AC-04 | TASK-007 | Run giả quá TTL, janitor đồng thời finalize, lỗi sau mở PR, sau đó xác minh trên repo thử | Một chủ khoá, một PR, nhãn khớp khi chạy lại |
| AC-05 | TASK-008 | Phản hồi model giả: có token, thiếu token, hết lượt gói, retry và thiếu dòng ledger | Tổng token khớp từng lần gọi, không gọi lại khi hết lượt, phục hồi dòng thiếu không ghi trùng |
| AC-06 | TASK-009 | Repo thử, issue sửa sau khi gắn nhãn, 3–5 SPEC thật | So hash, AC → test, kết quả script kiểm test, số phiên model và PR được Owner duyệt |
| AC-07 | TASK-010, TASK-011 | Runner tách biệt, patch hợp lệ, patch sửa test khoá, đổi SHA, tắt AI giữa run | Không publish trường hợp lỗi, diff đúng bản verify, CI xanh và khoá nhả trước review |
| AC-08 | TASK-012 | Đối soát Actions, PR, ledger và thời gian Owner trên 10 issue | Tính lại chỉ số kể cả retry, báo thiếu mẫu và ghi quyết định Owner |

## 4. Test data and isolation

- Dùng dữ liệu giả lập/an toàn.
- Không đưa production secrets hoặc dữ liệu cá nhân vào test.
- Test độc lập, có setup/cleanup rõ.
- Tránh phụ thuộc thứ tự chạy hoặc trạng thái máy cá nhân.
- External dependency cần mock/fake ở unit level; integration test phải kiểm chứng boundary thật khi khả thi.

## 5. Commands and environment

- Commands: chỉ có một nguồn là `CLAUDE.md` §2. Không ghi lặp lại ở đây.
- Môi trường test: không có DB hay service phụ. Test script chạy bằng bats 1.13.0 (`npx`), với `gh` giả (`tests/ai/fixtures/gh`) giữ trạng thái trong `$BATS_TEST_TMPDIR`.
- Cách cô lập test integration: `gh` giả chỉ nhận đúng các endpoint REST mà script dùng; endpoint lạ thì thoát 99 để test lộ lỗi. Hành vi thật của GitHub API (tạo ref ngoài `heads/`, secret environment trong reusable workflow, OIDC) **không** mô phỏng được: kiểm bằng kịch bản thủ công trên repo thử (TASK-003 Verification).

## 6. CI policy

- [CI platform](../.github/workflows/ci.yml) chạy trên PR và khi push vào `testing` hoặc `main`. `ci-gate` yêu cầu `docs`, `quality`, `zizmor` và `python-sample` thành công. Kiểm riêng kết quả của PR, SHA tích hợp trên `testing` và SHA sau merge trên `main` theo [RUNBOOK §1](RUNBOOK.md).
- Kiểm tra riêng [CI sản phẩm](../.github/workflows/product-ci.yml) bằng 5 PR thử trong [README](../README.md#kiểm-chứng-trên-github). Ghi kết quả của check `ci / ci-gate` vào TASK-002.
- Flaky test phải được điều tra; quy tắc skip/nới test xem `QUALITY_GATES.md` §4.

## 7. Coverage policy

Coverage là tín hiệu, không phải mục tiêu duy nhất.
Ưu tiên coverage cho:
- Business rules quan trọng.
- Authorization/security boundaries.
- Data mutation và state transitions.
- Error handling và recovery.
- Regression-prone workflows.

Coverage threshold: repo này không đo coverage cho bash; mỗi quy tắc trong `DOMAIN.md` phải có ít nhất một test bats. Repo sản phẩm: độ phủ dòng thay đổi ≥ 85% (`diff-cover` trong `product-ci.yml`), mutation testing từ GĐ6.

## 8. Release verification

Ghi lại:
- Phiên bản/build được kiểm tra.
- Môi trường.
- Test/smoke đã chạy.
- Kết quả.
- Known issues.
- Rollback/recovery notes khi cần.

## 9. AI-assisted bug hunting (bug-hunter)

Công cụ: skill bên thứ ba [`codexstar69/bug-hunter`](https://github.com/codexstar69/bug-hunter). Skill gồm các agent Hunter tìm bug security, logic và runtime; agent Skeptic đọc lại source và tìm cách bác bỏ từng phát hiện; agent Referee quyết định phát hiện nào được giữ. Cách cài xem [RECOMMENDED](RECOMMENDED.md).

| Risk của task | Bug hunt |
|---|---|
| Low | Không cần |
| Medium | Khuyến nghị, nhất là với logic nghiệp vụ, auth, xử lý dữ liệu, xử lý lỗi |
| High | **Bắt buộc** trước khi đưa sang review (`QUALITY_GATES.md` §2) |

Quy tắc:
- **Phạm vi:** chạy trên diff của task hoặc trên module bị ảnh hưởng. Không quét cả repo nếu không cần.
- **Chỉ đọc kết quả, không nhận code sửa tự động:** chỉ dùng báo cáo phát hiện. Không merge hay áp dụng branch auto-fix của skill, vì thay đổi phải nằm trong TASK và đúng scope (`CLAUDE.md` §5–§6).
- **Xác minh:** mỗi phát hiện phải được người hoặc agent xác minh lại bằng `file:line` và bằng việc tái hiện được. Kết luận của skill chưa phải bằng chứng.
- **Bug đã xác nhận:** xử lý theo quy trình bug ở §3: viết test tái hiện, chạy cho đỏ, rồi mới sửa. Sửa ngay trong TASK hiện tại nếu thuộc scope; nếu không thuộc scope thì mở TASK mới.
- **Phát hiện bị bác bỏ hoặc không tái hiện được:** ghi lý do một dòng trong Handoff. Không viết test giả cho các phát hiện này.
- **Ghi nhận:** ghi vào mục Handoff của task file: công cụ và version, phạm vi đã quét, số phát hiện được xác nhận / bị bác bỏ.
- Bug hunt **không thay thế** test tự động hay review của người. Không chạy được (chưa cài, hết quota…) thì ghi rõ "chưa chạy bug hunt" kèm lý do. Với task High, việc chưa chạy cần Owner chấp nhận.
