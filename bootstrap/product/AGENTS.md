# AGENTS.md

Ngữ cảnh cho agent. Giữ dưới 100 dòng. Quy ước nào ép được bằng linter thì ép bằng linter, không viết ở đây.

## Cấu trúc
- `packages/*`: mã TypeScript (npm workspaces).
- `py/*` hoặc `src/`: mã Python (uv workspace).
- `spec/<id>.md`: SPEC đã duyệt. Đọc SPEC của task trước khi sửa code.
- `tests/acceptance/<id>/`: test chấp nhận. **Không được sửa.**

## Lệnh (CI chạy đúng các lệnh này)
TypeScript:
- `npm run format:check`, `npm run lint`, `npm run typecheck`
- `npm run test:coverage`: unit test, ghi `coverage/lcov.info`, không chạy `tests/acceptance`.

Python:
- `uv run ruff format --check`, `uv run ruff check`, `uv run pyright` (strict)
- `uv run pytest --ignore=tests/acceptance --cov`

Test chấp nhận: `tests/acceptance/<id>/**/*.test.ts` (vitest) và `tests/acceptance/<id>/**/test_*.py` (pytest).

## Test chấp nhận và SPEC
- `spec/` chỉ chứa `<số>.md` và `_TEMPLATE.md`. SPEC và test chấp nhận của nó phải nằm trong **cùng một PR**.
- Tên test bắt đầu bằng mã AC: Vitest `test('AC1: mô tả', ...)`, pytest `def test_ac1_mo_ta():`. Một AC có thể có nhiều test.
- Không bọc test chấp nhận trong `describe`, vì tên test phải bắt đầu bằng mã AC.
- **Không import tĩnh code chưa tồn tại.** Import hỏng là lỗi môi trường, không phải test đỏ hợp lệ. Dùng mẫu import động:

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

## Cổng chất lượng
- Độ phủ trên dòng thay đổi ≥ 85%. Viết unit test cho mọi nhánh mới.
- Test chấp nhận của SPEC `status: done` phải xanh.

## Vùng cấm sửa
`.github/**`, `.claude/**`, `.mcp.json`, `CLAUDE.md`, `AGENTS.md`, `CODEOWNERS`, `.tool-versions`,
`spec/**`, `tests/acceptance/**`, `scripts/**`, `tools/**`, `package.json`, lockfile (`package-lock.json`, `uv.lock`).
Patch chạm vào các đường dẫn này bị từ chối.

File mà cấu hình test, lint, typecheck hay lệnh trong `package.json` trỏ tới (vd `setupFiles`, plugin) phải nằm trong
`scripts/` hoặc `tools/`, hoặc tên là `vitest.setup.*`, `conftest.py`. Đặt chỗ khác thì patch của AI sửa được nó.

## Quy ước
- Không thêm dependency trừ khi task có nhãn `deps`.
- Không tắt rule lint hay type bằng comment.
