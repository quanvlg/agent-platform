# CONTRACTS — Định dạng dùng chung giữa các gói việc

Các gói được làm song song nên phải theo đúng trang này. Cần đổi thì dừng và báo; không tự đổi ở một phía.

**Trạng thái:** phần ghi *(có sẵn)* đã có trong mã. Phần còn lại là thiết kế cho các gói sắp làm. Mục nào đã thử thật thì ghi "Đã thử".

## 1. Tên và nhãn

| Thứ | Giá trị |
|---|---|
| Nhãn kích hoạt *(có sẵn)* | `ai:plan`, `ai:build` |
| Nhãn trạng thái *(có sẵn)* | `ai:running`, `ai:done`, `ai:failed`; mỗi lúc chỉ có một |
| ID của SPEC | Số issue: `spec/42.md`, `tests/acceptance/42/` |
| Nhánh do AI tạo | `ai/<mode>-<issue>-<run_id>-<attempt>`, ví dụ `ai/build-42-9001-1` |
| `attempt` | `GITHUB_RUN_ATTEMPT`, bắt đầu từ 1 |

## 2. SPEC và test chấp nhận

- Front-matter có `id`, `status: approved|done`, `size: S|M` *(có sẵn trong mẫu)*.
- Mỗi tiêu chí là một dòng `- [ ] **AC1**: ...` trong mục `## Acceptance criteria`. Trong mục đó, dòng có checkbox hoặc bắt đầu bằng `AC<số>` mà sai mẫu này thì SPEC không đạt.
- **Trong `tests/acceptance/` chỉ có `<id>/**/*.test.ts` và `<id>/**/test_*.py`**, không ẩn, không symlink; ngoài ra chỉ bỏ qua `.gitkeep` ở gốc và `__pycache__/*.pyc`. `conftest.py`, helper, dữ liệu thử và snapshot phải đặt ngoài thư mục này. `<id>` là số không có 0 ở đầu. SPEC chỉ nằm ở `spec/<id>.md`.
- **Tên test bắt đầu bằng mã AC.** Vitest: `test('AC1: mô tả', ...)`. pytest: `def test_ac1_mo_ta():`. Một AC có thể có nhiều test.
- **Tên file test do AI viết:** `*.test.ts` hoặc `test_*.py`. Mỗi phần của đường dẫn sau `tests/acceptance/<id>/` chỉ gồm `A-Z a-z 0-9 . _ -`, tối đa 64 ký tự, không bắt đầu bằng dấu chấm, không phải `node_modules` hay `__pycache__`. Lý do: tên file đi vào prompt của Worker. `check_patch.sh` kiểm ở chế độ `plan`.
- **Không import tĩnh code chưa tồn tại.** Import hỏng là lỗi môi trường, không phải test đỏ hợp lệ. Dùng mẫu sau (Đã thử với Vitest 5.1.1 và pytest, 2026-12-22):

```ts
import { expect, test } from 'vitest';

const load = async (path: string): Promise<Record<string, unknown>> => {
  try {
    return (await import(path)) as Record<string, unknown>;
  } catch {
    return {};
  }
};

test('AC1: bỏ dấu tiếng Việt', async () => {
  const m = await load('../../../src/slug.ts');
  expect(m['slugify'], 'chưa có slugify').toBeTypeOf('function');
  const slugify = m['slugify'] as (text: string) => string;
  expect(slugify('Xin chào')).toBe('xin-chao');
});
```

```python
import importlib
from types import ModuleType


def load(name: str) -> ModuleType | None:
    try:
        return importlib.import_module(name)
    except ModuleNotFoundError:
        return None


def test_ac1_bo_dau() -> None:
    m = load("slug")
    assert m is not None, "chưa có module slug"
    assert m.slugify("Xin chào") == "xin-chao"
```

## 3. Báo cáo test: JUnit XML

Cả hai công cụ đều xuất JUnit. Lệnh:

```sh
npx --no -- vitest run "$dir" --bail=0 --reporter=default --reporter=junit --outputFile="$out"
uv run --frozen pytest -q --continue-on-collection-errors --maxfail=0 "$dir" --junitxml="$out"
```

Cách phân loại từng `<testcase>` (Đã thử):

| Trong XML | Loại |
|---|---|
| Không có thẻ con | `pass` |
| `<skipped>` | `skip` |
| `<failure>` có `type="AssertionError"` (Vitest) | `assert` |
| `<failure>` không có `type`, `message` bắt đầu bằng `AssertionError` hoặc `assert ` (pytest) | `assert` |
| `<failure>` khác, hoặc `<error>` | `error` |

Quyết định:

| `status` | Đạt khi |
|---|---|
| `approved` | Mỗi AC có ít nhất một test `assert`; không có `error`, `skip`; mọi test đều gắn với một AC có trong SPEC |
| `done` | Mỗi AC có ít nhất một test; tất cả là `pass` |

File XML thiếu, không đọc được hoặc không có test nào thì không đạt. Mã thoát của pytest cũng phải khớp:

| `status` | Mã thoát pytest được nhận |
|---|---|
| `done` | 0 |
| `approved`, chỉ có pytest | 1 |
| `approved`, có cả Vitest và pytest | 0 hoặc 1 |

Plugin làm pytest thoát mã 1 dù test xanh (vd. `--cov-fail-under` trong `addopts`) thì SPEC `done` trượt.

**So file hai chiều.** Danh sách file test đọc từ đĩa trước khi chạy phải khớp `classname` trong báo cáo của đúng công cụ đó: file nào không có test trong báo cáo, test nào của file khác, hoặc `classname` khớp nhiều file thì không đạt. `classname` của Vitest là đường dẫn file; của pytest là đường dẫn đổi `/` thành `.`, có thể thêm tên class.

Hai cách bố trí sau bị trượt dù test đúng (đã tái hiện): cấu hình pytest nằm trong `tests/`, nên classname không bắt đầu bằng `tests.`; `test_a.py` cạnh thư mục `test_a/`.

`acceptance.sh` nạp bộ chấm và mọi SPEC vào bộ nhớ trước khi chạy test đầu tiên, nên test sửa các file đó không đổi được kết quả. **Giới hạn:** báo cáo JUnit do tiến trình test ghi và test chạy cùng user, nên test cố ý vẫn giả được báo cáo, cả ở `verify` lẫn CI. Người duyệt phải đọc file test.

**Test bị bỏ trong file đã chạy** không bị phát hiện, vì việc so chỉ tới mức file (đã tái hiện với pytest):

- Test pytest cố ý dừng phiên bằng một mã thoát trùng với mã được nhận ở bảng trên: các test sau trong file không chạy. Ví dụ, trong teardown của fixture:
  - `pytest.exit(returncode=0)` khi SPEC `done`, hoặc khi SPEC `approved` có cả Vitest và pytest.
  - `pytest.exit(returncode=1)` khi SPEC `approved` chỉ có pytest. `session.shouldfail` ở SPEC `approved` cũng vậy.
- `addopts = "-k ..."` trong cấu hình repo: test không khớp bị loại.
- Class test có `__init__`: pytest bỏ qua cả class, chỉ in cảnh báo.

## 4. Dữ liệu chuyển giữa các job

Artifact `agent-output-<vòng>`, thư mục `out/`; job sau tải theo ID artifact (output `artifact_id` của job `agent_<vòng>`):

| File | Nội dung |
|---|---|
| `patch.diff` | Kết quả `git diff --binary <base_sha>` sau `git add -A` (dùng `--cached`) |
| `meta.json` | `{"schema":1,"mode":"build","issue":42,"round":1,"base_sha":"…","patch_sha256":"…"}` |
| `usage.jsonl` | Mỗi lần gọi model một dòng, theo §5 |

Job `agent_<vòng>` còn xuất `patch_sha256` bằng **output của job**; `base_sha` lấy từ `agent_1` cho cả hai vòng. `publish` so patch với output này, không tin artifact, vì job `verify_<vòng>` có chạy code của AI. `publish` lấy artifact và sha256 của cùng vòng đạt.

Kết quả `verify` là output `result`: `pass`, `fail_code` (sửa code được) hoặc `fail_infra`. Workflow chỉ lấy nó từ mã thoát của `verify.sh` (§7), vì code của AI ghi được vào stdout. Ở chế độ `plan`, `fail_code` dừng với `spec_invalid`, `fail_infra` dừng với `infra`. Ở chế độ `build`, `fail_code` không làm job đỏ: vòng một thì sang `agent_2`, vòng hai thì dừng với `rounds_exhausted`. Log vòng một là artifact `verify-log-1` (một file `verify.log`, tối đa 64 KiB). Log gửi cho vòng hai cắt còn 200 dòng cuối và luôn coi là dữ liệu không tin cậy.

## 5. Token và sổ cái

Một dòng `usage.jsonl`:

```json
{"role":"worker","round":1,"model":"claude-sonnet-5-6","input":6,"output":997,"cache_write":7420,"cache_read":13317,"result":"ok"}
```

Lấy từ JSON của `claude -p --output-format json` (Đã thử với bản 2.1.355):

| Trường | Đường dẫn trong JSON |
|---|---|
| `model` | khoá của `.modelUsage` (nhiều model thì mỗi model một dòng) |
| `input`, `output` | `.modelUsage[m].inputTokens`, `.outputTokens` |
| `cache_write`, `cache_read` | `.modelUsage[m].cacheCreationInputTokens`, `.cacheReadInputTokens` |

- Thiếu số liệu thì ghi `null`, **không ghi 0**.
- Dòng sổ cái giữ mọi trường *(có sẵn)* của `finalize.sh`, thêm `attempt` và `usage` (mảng các dòng trên). `tokens` là tổng bốn loại; có một `null` thì tổng là `null`.
- Chắc chắn chưa gọi model ở mọi vòng (tailnet, preflight, cài đặt lỗi, `AI_ENABLED` tắt) thì `tokens` là `0`, `usage` là `[]`. Đã gọi, hoặc không biết (job bị huỷ, output trống), mà thiếu usage của một vòng thì `tokens` là `null`. Job `agent_<vòng>` báo bằng output `model_called`: `true` được ghi trước khi gọi `run_model.sh`.
- `rounds` là số vòng đã gọi model; `null` khi không biết. "Re-run failed jobs" không gọi model, nên attempt đó ghi `rounds` và `tokens` là `0`.
- Khoá chống trùng: cặp `run_id` và `attempt`.

## 6. Mã lý do khi dừng

Job `agent_<vòng>`, `verify_<vòng>`, `publish` xuất mã bằng output `reason`; `finalize` lấy mã của job lỗi đầu tiên. Lỗi không thuộc bảng này thì `reason` trống và `finalize` ghi tên job lỗi.

| Mã | Nghĩa |
|---|---|
| `quota` | Gói thuê bao hết lượt; không tự gọi lại |
| `infra` | Mạng, OmniRoute, cài thư viện, chuẩn bị prompt |
| `timeout` | Model chạy quá thời gian |
| `model_error` | Model trả lỗi khác, hoặc không tạo thay đổi nào (vòng hai: patch y hệt vòng một) |
| `rounds_exhausted` | Hết hai vòng mà test vẫn đỏ |
| `patch_forbidden` | Patch chạm đường dẫn cấm, quá cỡ (cỡ S, hoặc file patch trên 64 KiB), hoặc có nội dung hay tên file bị cấm: byte NUL, không phải UTF-8, CR không đi cùng LF, U+2028/2029, ký tự không hiển thị, đường dẫn mới trùng đường dẫn khác khi không phân biệt hoa thường hay dạng Unicode |
| `spec_invalid` | SPEC hoặc test không đạt §2, §3 |
| `base_moved` | `main` đã đổi so với `base_sha` |
| `pr_exists` | Đã có PR mở khác nội dung cho issue này |
| `ai_disabled` | `AI_ENABLED` bị tắt giữa chừng |

## 7. Script và mã thoát

Quy ước chung: `0` thành công, `1` lỗi không lường trước, `2` gọi sai tham số.

| Script | Gọi | Mã thoát riêng | Gói |
|---|---|---|---|
| `scripts/ai/lock.sh` *(có sẵn)* | `acquire`, `inspect`, `release`, `release-stale` | 3 bận · 4 không có khoá · 5 khoá của run khác | — |
| `scripts/ci/acceptance_report.py` | `<spec.md> <junit.xml>...` | 1 không đạt, in từng lý do ra stderr | W006-1 |
| `scripts/ai/pr.sh` | `ensure <mode> <issue> <branch> <patch_sha256> <base_sha> <title> <body-file>` in số PR · `find <mode> <issue> <patch_sha256> <base_sha>` chỉ tìm, in số PR hoặc không in gì; env `PR_AUTHOR` là login của bot App | 6 có PR mở khác nội dung hoặc khác tác giả | W007-4 |
| `scripts/ai/usage.sh` | `<role> <round> <claude.json>` in dòng JSONL | — | W008-1 |
| `scripts/ai/reconcile.sh` | `<YYYY-MM>` in run thiếu dòng sổ cái | 3 có dòng thiếu | W008-3 |
| `scripts/ai/prepare_plan.sh` | env `ISSUE_NUMBER`, `ISSUE_TITLE`, `ISSUE_BODY`, `EXPECTED_SHA256`, `OUT`; ghi `$OUT/prompt.md` | — | W009-2 |
| `scripts/ai/prepare_build.sh` | env `ISSUE_NUMBER`, `REPO_DIR` (checkout tại `base_sha`), `OUT`; vòng hai thêm `FEEDBACK_DIFF`, `FEEDBACK_LOG`; ghi `$OUT/prompt.md` | 13 `spec_invalid` | W010-1 |
| `scripts/ai/run_model.sh` | `<role> <round> <prompt-file> <workdir> <out-dir>` | 10 `quota` · 11 `timeout` · 12 `model_error` | W009-1 |
| `scripts/ai/check_patch.sh` | `<mode> <issue> <size> <patch> <repo>` | 7 `patch_forbidden` | W009-3 |
| `scripts/ai/publish.sh` | `<mode> <issue> <size> <out-dir> <repo-dir>` in số PR; env ghi ở đầu file | 6, 7, 8 `base_moved`, 9 `ai_disabled`, 13 `spec_invalid` | W009-4, W011-2 |
| `scripts/ai/run_result.sh` | env `NEEDS` (`toJSON(needs)`), `MODE`; in `{"result","reason","agent_reason","rounds"}` | — | W010-3 |
| `scripts/ai/verify.sh` | `<mode> <issue> <patch> <repo>`; kết quả là mã thoát, stdout chỉ để người đọc | 0 `pass` · 14 `fail_code` · 15 `fail_infra`; mã khác cũng coi là `fail_infra` | W009-5, W010-2 |

## 8. Chạy model an toàn

```sh
CLAUDE_CODE_MAX_RETRIES=0 claude -p --restricted --strict-mcp-config --tools "Read,Edit,Write,Glob,Grep" \
  --permission-mode acceptEdits --model "$MODEL" --no-session-persistence \
  --output-format json < prompt.md > result.json
```

Đã thử ngày 2026-12-22 trên macOS với bản 2.1.355: ghi file trong thư mục làm việc được; đọc file ngoài thư mục và ghi `.claude/` bị từ chối; hook trong `.claude/settings.json` không chạy.

Đã thử ngày 2026-12-23 trên runner `ubuntu-24.04` với bản 2.1.355 thật và server model giả (`tests/isolation/p2.sh`, [run 51228672349](https://github.com/quanvlg/agent-platform/actions/runs/51228672349)): năm công cụ đều dùng được trong thư mục làm việc. Bị từ chối: đọc `/proc/self/environ`; Read, Grep, Glob, Edit, Write ngoài thư mục; đọc qua symlink trỏ ra ngoài; ghi `.claude/settings.json`. Chưa thử trên Linux: hook trong `.claude/settings.json` có sẵn.

`CLAUDE_CODE_MAX_RETRIES=0` để hết lượt thì dừng ngay với `quota`: mặc định claude tự gọi lại 10 lần ([tài liệu](https://code.claude.com/docs/en/env-vars)). Tài liệu không nói rõ nghĩa của `0`; `tests/isolation/p2_retry.sh` kiểm bằng claude thật rằng 429 và 500 đều chỉ gọi một lần. Đổi lại, lỗi mạng hoặc 5xx thoáng qua cũng làm run dừng (`model_error`); Owner gắn lại nhãn.
