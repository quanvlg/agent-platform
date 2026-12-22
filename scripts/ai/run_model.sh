#!/usr/bin/env bash
# Gọi model cách ly (CONTRACTS §8). Model không có shell, không thấy biến môi trường nào ngoài
# danh sách cho phép.
# Dùng: run_model.sh <boss|worker> <round> <prompt-file> <workdir> <out-dir>
#   0 xong | 10 quota | 11 timeout | 12 model_error | 2 gọi sai | 1 lỗi khác
# Env: ANTHROPIC_BASE_URL, ANTHROPIC_AUTH_TOKEN, MODEL_TIMEOUT (giây, mặc định 720).
# Ghi nối <out-dir>/usage.jsonl. Không in output của claude: log của repo công khai.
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

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
model="$(jq -er --arg r "$role" '.[$r] | strings' "$dir/../../ai/models.json")" \
  || fail 1 "ai/models.json không có model cho vai $role"
[[ "$model" =~ ^[A-Za-z0-9][A-Za-z0-9._/:-]*$ ]] || fail 1 "tên model không hợp lệ trong ai/models.json"

mkdir -p "$out"
out="$(cd "$out" && pwd)"
tmp="$(mktemp -d)"
pid=""
# Diệt cả process group: timeout không chắc dừng được tiến trình cháu lờ TERM.
stop() { [[ -z "$pid" ]] || kill -KILL -- "-$pid" 2>/dev/null || true; pid=""; }
trap 'stop; rm -r "$tmp"' EXIT
trap 'exit 1' INT TERM
mkdir "$tmp/home"

exec 3<"$prompt"
# set -m: tiến trình nền có process group riêng, pid cũng là pgid.
set -m
(
  cd "$workdir"
  exec env -i PATH="$PATH" HOME="$tmp/home" \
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
  "$dir/usage.sh" "$role" "$round" "$tmp/result.json" >>"$out/usage.jsonl" \
    || fail 1 "không ghi được usage"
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
