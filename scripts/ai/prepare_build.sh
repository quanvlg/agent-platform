#!/usr/bin/env bash
# Chuẩn bị đầu vào cho Worker: điền ai/prompts/worker.md, ghi $OUT/prompt.md.
# SPEC và tên test đọc từ commit HEAD của REPO_DIR, nên bản Worker sửa ở vòng một không lọt vào.
# SPEC, diff và log là dữ liệu không tin cậy: jq thay một lượt, không qua sed hay eval, chỗ {{...}}
# nằm trong dữ liệu không bị thay lần nữa.
# Env: ISSUE_NUMBER, REPO_DIR (checkout tại base_sha), OUT.
#      Vòng hai thêm cả hai: FEEDBACK_DIFF, FEEDBACK_LOG (đường dẫn file).
#   0 đã ghi | 13 spec_invalid (in lý do) | 2 thiếu biến hoặc sai tham số | 1 lỗi khác
set -euo pipefail

bad() { echo "prepare_build.sh: $1" >&2; exit 2; }
invalid() { echo "::error::spec_invalid: $1" >&2; exit 13; }

for name in ISSUE_NUMBER REPO_DIR OUT; do
  [[ -n "${!name:-}" ]] || bad "thiếu biến $name"
done
[[ "$ISSUE_NUMBER" =~ ^[1-9][0-9]*$ ]] || bad "ISSUE_NUMBER phải là số"
diff_file="${FEEDBACK_DIFF:-}" log_file="${FEEDBACK_LOG:-}"
if [[ -n "$diff_file$log_file" ]]; then
  [[ -f "$diff_file" && -f "$log_file" ]] || bad "FEEDBACK_DIFF và FEEDBACK_LOG phải cùng là file có thật"
else
  diff_file=/dev/null log_file=/dev/null
fi

template="$(cd "$(dirname "$0")/../.." && pwd)/ai/prompts/worker.md"
spec="spec/$ISSUE_NUMBER.md"
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT

repo_git() { git -C "$REPO_DIR" -c core.quotePath=false "$@" || exit 1; }

entry="$(repo_git ls-tree HEAD -- "$spec")"
[[ "$entry" == "100644 blob "* ]] || invalid "không có $spec trên nhánh gốc"
repo_git cat-file blob "HEAD:$spec" >"$tmp/spec"

# Mỗi khoá đúng một dòng, để acceptance.sh không thể đọc ra giá trị khác.
reason="$(jq -nr --rawfile spec "$tmp/spec" --arg id "$ISSUE_NUMBER" '
  ($spec | split("\n")) as $lines
  | ($lines[1:] | index("---")) as $end
  | if $lines[0] != "---" or $end == null then "thiếu front-matter ở đầu file"
    else $lines[1:$end + 1] as $fm
    | def only($key; $value):
        [$fm[] | select(test("^\\s*" + $key + "\\s*:"; "i"))]
        | length == 1 and (.[0] | test("^" + $key + ": " + $value + "( +#.*)?$"));
      if any($fm[]; test("[\\x00-\\x1f\\x7f]")) then "front-matter có ký tự điều khiển"
      elif only("id"; "(" + $id + "|\"" + $id + "\"|\u0027" + $id + "\u0027)") | not then "id phải là " + $id
      elif only("status"; "approved") | not then "status phải là approved"
      elif only("size"; "S") | not then "size phải là S"
      else "" end
    end')"
[[ -z "$reason" ]] || invalid "$spec: $reason"

tests_dir="tests/acceptance/$ISSUE_NUMBER"
repo_git ls-tree -r --name-only HEAD -- "$tests_dir/" >"$tmp/all"
grep -E '(/test_[^/]*\.py|\.test\.ts)"?$' "$tmp/all" >"$tmp/tests" || invalid "không có file test nào trong $tests_dir"

sha256() {
  if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -d' ' -f1
}
# Dấu bọc chứa hash của chính SPEC nên SPEC không tự viết được dấu đóng.
tag="untrusted-spec-$(sha256 <"$tmp/spec")"

mkdir -p "$OUT"
jq -nj --rawfile tpl "$template" --rawfile spec "$tmp/spec" --rawfile tests "$tmp/tests" \
  --rawfile diff "$diff_file" --rawfile log "$log_file" \
  --arg id "$ISSUE_NUMBER" --arg tag "$tag" '
  # Bỏ mã màu và ký tự điều khiển (trừ tab, xuống dòng), giữ 200 dòng cuối, tối đa 20000 ký tự.
  def tidy:
    gsub("\u001b\\[[0-9;?]*[A-Za-z]"; "")
    | explode | map(select(. == 9 or . == 10 or (. >= 32 and . < 127) or . >= 160)) | implode
    | rtrimstr("\n") | split("\n")
    | (length - 200) as $cut
    | (if $cut > 0 then "[đã bỏ \($cut) dòng đầu]\n" else "" end) as $note
    | (.[-200:] | join("\n")) as $text
    | if ($text | length) > 20000 then "[đã cắt, còn 20000 ký tự cuối]\n" + $text[-20000:]
      else $note + $text end;
  (if $diff + $log == "" then ""
   else "Diff vòng trước:\n" + ($diff | tidy) + "\n\nLog kiểm tra:\n" + ($log | tidy) end) as $feedback
  | {ISSUE_ID: $id, SPEC_TAG: $tag, SPEC: ($spec | rtrimstr("\n")), FEEDBACK: $feedback,
     TESTS: ($tests | rtrimstr("\n") | split("\n") | map("- " + .) | join("\n"))} as $v
  | $tpl | gsub("\\{\\{(?<k>ISSUE_ID|SPEC_TAG|SPEC|TESTS|FEEDBACK)\\}\\}"; $v[.k])
' >"$tmp/prompt"
mv "$tmp/prompt" "$OUT/prompt.md"
