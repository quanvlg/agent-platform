# AGENTS.md

Ngữ cảnh cho agent. Giữ dưới 100 dòng. Quy ước nào ép được bằng linter thì ép bằng linter, không viết ở đây.

## Cấu trúc
- `packages/*`: mã TypeScript (pnpm workspace).
- `py/*` hoặc `src/`: mã Python (uv workspace).
- `spec/<id>.md`: SPEC đã duyệt. Đọc SPEC của task trước khi sửa code.
- `tests/acceptance/<id>/`: test chấp nhận. **Không được sửa.**

## Lệnh (CI chạy đúng các lệnh này)
TypeScript:
- `pnpm run format:check`, `pnpm run lint`, `pnpm run typecheck`
- `pnpm run test:coverage`: unit test, ghi `coverage/lcov.info`, không chạy `tests/acceptance`.

Python:
- `uv run ruff format --check`, `uv run ruff check`, `uv run pyright` (strict)
- `uv run pytest --ignore=tests/acceptance --cov`

Test chấp nhận: `tests/acceptance/<id>/**/*.test.ts` (vitest) và `tests/acceptance/<id>/**/test_*.py` (pytest).

## Cổng chất lượng
- Độ phủ trên dòng thay đổi ≥ 85%. Viết unit test cho mọi nhánh mới.
- Test chấp nhận của SPEC `status: done` phải xanh.

## Vùng cấm sửa
`.github/**`, `.claude/**`, `.mcp.json`, `CLAUDE.md`, `AGENTS.md`, `CODEOWNERS`, `.tool-versions`,
`spec/**`, `tests/acceptance/**`, lockfile (`pnpm-lock.yaml`, `uv.lock`), mục `scripts` trong `package.json`.
Patch chạm vào các đường dẫn này bị từ chối.

## Quy ước
- Không thêm dependency trừ khi task có nhãn `deps`.
- Không tắt rule lint hay type bằng comment.
