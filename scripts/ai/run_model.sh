#!/usr/bin/env bash
# Gọi model cách ly (CONTRACTS §8). Model không có shell, không thấy biến môi trường nào ngoài
# danh sách cho phép.
# Dùng: run_model.sh <boss|worker> <round> <prompt-file> <workdir> <out-dir>
#   0 xong | 10 quota | 11 timeout | 12 model_error | 2 gọi sai | 1 lỗi khác
# Env: ANTHROPIC_BASE_URL, ANTHROPIC_AUTH_TOKEN, MODEL_TIMEOUT (giây, mặc định 720).
# Ghi nối <out-dir>/usage.jsonl. Đã gọi claude mà không có JSON dùng được (hết giờ, bị huỷ...) thì
# ghi một dòng null, để tổng token ở sổ cái là null chứ không thiếu. Không in output của claude: log của repo công khai.
set +x
set -euo pipefail

usage() { echo "Dùng: run_model.sh <boss|worker> <round> <prompt-file> <workdir> <out-dir>" >&2; exit 2; }
fail() { echo "run_model: $2" >&2; exit "$1"; }

(( $# == 5 )) || usage
role="$1" round="$2" prompt="$3" workdir="$4" out="$5"
[[ "$role" == boss || "$role" == worker ]] || usage
[[ "$round" =~ ^[1-9][0-9]*$ ]] || usage
[[ -f "$prompt" && -d "$workdir" ]] || usage
limit="${MODEL_TIMEOUT:-720}"
[[ "$limit" =~ ^[1-9][0-9]*$ ]] || usage
[[ -n "${ANTHROPIC_BASE_URL:-}" ]] || fail 2 "ANTHROPIC_BASE_URL chưa đặt"
[[ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]] || fail 2 "ANTHROPIC_AUTH_TOKEN chưa đặt"

timeout_bin="$(command -v timeout || command -v gtimeout)" \
  || fail 1 "cần lệnh timeout hoặc gtimeout (macOS: brew install coreutils)"

command -v claude >/dev/null || fail 1 "không có lệnh claude"

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
model="$(jq -er --arg r "$role" '.[$r] | strings' "$dir/../../ai/models.json")" \
  || fail 1 "ai/models.json không có model cho vai $role"
# Cùng luật với read_usage trong finalize.sh (test đối chiếu ở run_model.bats). Sau dấu ":" không có
# "/", nên URL và địa chỉ host:cổng/đường-dẫn không lọt vào sổ cái công khai.
valid_model() {
  local LC_ALL=C re='^[A-Za-z0-9][][A-Za-z0-9._/-]*(:[][A-Za-z0-9._-]+)*$'
  [[ "$1" =~ $re ]] && (( ${#1} <= 100 ))
}
valid_model "$model" || fail 1 "tên model không hợp lệ trong ai/models.json"

mkdir -p "$out"
out="$(cd "$out" && pwd)"
tmp="$(mktemp -d)"
pid=""
# Diệt cả process group: timeout không chắc dừng được tiến trình cháu lờ TERM.
stop() { [[ -z "$pid" ]] || kill -KILL -- "-$pid" 2>/dev/null || true; pid=""; }
called="" recorded=""
# record <file JSON>: ghi usage của lần gọi này.
record() {
  recorded=1
  "$dir/usage.sh" "$role" "$round" "$1" >>"$out/usage.jsonl"
}
# shellcheck disable=SC2317,SC2329  # gọi qua trap
cleanup() {
  stop
  if [[ -n "$called" && -z "$recorded" ]]; then
    echo '{}' >"$tmp/empty.json"
    record "$tmp/empty.json" || echo "run_model: không ghi được usage" >&2
  fi
  rm -r "$tmp"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
mkdir "$tmp/home"

exec 3<"$prompt"
# set -m: tiến trình nền có process group riêng, pid cũng là pgid.
called=1
set -m
(
  cd "$workdir"
  # MAX_RETRIES=0: mặc định claude tự gọi lại 10 lần khi gặp 429, trái với "quota thì dừng" (CONTRACTS §6).
  exec env -i PATH="$PATH" HOME="$tmp/home" CLAUDE_CODE_MAX_RETRIES=0 \
    ANTHROPIC_BASE_URL="$ANTHROPIC_BASE_URL" ANTHROPIC_AUTH_TOKEN="$ANTHROPIC_AUTH_TOKEN" \
    "$timeout_bin" -k 10 "$limit" \
    claude -p --restricted --strict-mcp-config --tools "Read,Edit,Write,Glob,Grep" \
    --permission-mode acceptEdits --model "$model" --no-session-persistence \
    --output-format json
) <&3 >"$tmp/result.json" 2>/dev/null &
pid=$!
set +m
exec 3<&-
rc=0
SECONDS=0
wait "$pid" || rc=$?
elapsed=$SECONDS
stop

json=0
if jq -es 'length == 1 and (.[0] | type) == "object"' "$tmp/result.json" >/dev/null 2>&1; then
  json=1
  record "$tmp/result.json" || fail 1 "không ghi được usage"
fi

# 124: timeout đã dừng; 137: phải KILL sau thời gian ân hạn.
if (( rc == 124 || (rc == 137 && elapsed >= limit) )); then
  fail 11 "model chạy quá ${limit}s"
fi
(( json )) || fail 12 "claude không trả JSON (mã $rc)"
if jq -e '.is_error == true and .api_error_status == 429' "$tmp/result.json" >/dev/null; then
  fail 10 "quota: API trả 429"
fi
if ! jq -e '.is_error == false' "$tmp/result.json" >/dev/null || (( rc != 0 )); then
  fail 12 "model trả lỗi (mã $rc)"
fi
