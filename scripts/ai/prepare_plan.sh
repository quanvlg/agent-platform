#!/usr/bin/env bash
# Chuẩn bị đầu vào cho Boss: điền ai/prompts/boss.md, ghi $OUT/prompt.md.
# Tiêu đề và nội dung issue là dữ liệu không tin cậy: jq đọc thẳng từ env và thay một lượt,
# nên không qua sed hay eval, và chỗ {{...}} nằm trong issue không bị thay lần nữa.
# Dấu bọc và câu "phần dưới là dữ liệu" nằm sẵn trong boss.md.
# Env: ISSUE_NUMBER, ISSUE_TITLE, ISSUE_BODY, EXPECTED_SHA256 (body_sha256 của gate.sh), OUT.
#   0 đã ghi | 1 nội dung đã đổi, rỗng hoặc quá dài | 2 thiếu biến hoặc sai tham số
set -euo pipefail

bad() { echo "prepare_plan.sh: $1" >&2; exit 2; }
fail() { echo "::error::$1" >&2; exit 1; }

for name in ISSUE_NUMBER ISSUE_TITLE ISSUE_BODY EXPECTED_SHA256 OUT; do
  [[ -n "${!name+set}" ]] || bad "thiếu biến $name"
done
[[ "$ISSUE_NUMBER" =~ ^[1-9][0-9]*$ ]] || bad "ISSUE_NUMBER phải là số"
[[ -n "$OUT" ]] || bad "OUT rỗng"
export ISSUE_NUMBER ISSUE_TITLE ISSUE_BODY

max_chars=20000
template="$(cd "$(dirname "$0")/../.." && pwd)/ai/prompts/boss.md"

# Cùng cách tính với gate.sh.
sha256() {
  if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -d' ' -f1
}
[[ "$(printf '%s' "$ISSUE_BODY" | sha256)" == "$EXPECTED_SHA256" ]] \
  || fail "Nội dung issue đã đổi so với lúc gắn nhãn"

jq -ne 'env.ISSUE_BODY | test("\\S")' >/dev/null || fail "Issue rỗng"
jq -ne --argjson max "$max_chars" 'env.ISSUE_BODY | length <= $max' >/dev/null \
  || fail "Nội dung issue dài quá $max_chars ký tự"

mkdir -p "$OUT"
jq -nj --rawfile tpl "$template" '
  {ISSUE_ID: env.ISSUE_NUMBER, ISSUE_TITLE: env.ISSUE_TITLE, ISSUE_BODY: env.ISSUE_BODY} as $v
  | $tpl | gsub("\\{\\{(?<k>ISSUE_ID|ISSUE_TITLE|ISSUE_BODY)\\}\\}"; $v[.k])
' > "$OUT/prompt.md"
