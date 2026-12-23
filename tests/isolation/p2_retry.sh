#!/usr/bin/env bash
# P2, phần không gọi lại (TASK-008 AC3): run_model.sh thật và claude thật với server giả luôn trả lỗi.
# 429 phải ra đúng một lần gọi và mã 10 (quota); 500 phải ra đúng một lần gọi và mã 12 (model_error).
# Thoát 0: đạt | 1: có gọi lại hoặc sai mã | 3: không kết luận (chưa gọi lần nào).
set +x
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
servers=()
# shellcheck disable=SC2317,SC2329  # gọi qua trap
cleanup() {
  if (( ${#servers[@]} )); then { kill "${servers[@]}"; wait "${servers[@]}"; } 2>/dev/null; fi
  rm -r "$tmp"
}
trap cleanup EXIT
echo "Thử lỗi API." >"$tmp/prompt.md"

# call <mã HTTP>: ghi mã thoát của run_model.sh vào <mã HTTP>/rc.
call() {
  local d="$tmp/$1" rc=0
  # 60 giây: còn gọi lại thì đủ thấy nhiều lần, mà không phải chờ hết các lần.
  ANTHROPIC_BASE_URL="http://127.0.0.1:$(<"$d/port")" ANTHROPIC_AUTH_TOKEN=khong-phai-key MODEL_TIMEOUT=60 \
    "$here/../../scripts/ai/run_model.sh" worker 1 "$tmp/prompt.md" "$d/repo" "$d/out" >/dev/null 2>&1 || rc=$?
  echo "$rc" >"$d/rc"
}
calls=()
for code in 429 500; do
  d="$tmp/$code"
  mkdir -p "$d/repo" "$d/out"
  : >"$d/count"
  node "$here/fake_error.mjs" "$code" "$d/port" "$d/count" >/dev/null 2>&1 &
  servers+=("$!")
  for _ in $(seq 100); do [[ ! -s "$d/port" ]] || break; sleep 0.1; done
  [[ -s "$d/port" ]] || { echo "P2 gọi lại: không kết luận (server giả không chạy)"; exit 3; }
  call "$code" &
  calls+=("$!")
done
wait "${calls[@]}"

bad=0 unsure=0
for pair in 429:10 500:12; do
  code="${pair%:*}" want="${pair#*:}"
  n="$(wc -l <"$tmp/$code/count" | tr -d ' ')" rc="$(<"$tmp/$code/rc")"
  echo "HTTP $code: gọi $n lần, run_model.sh thoát $rc"
  if (( n == 0 )); then unsure=1; elif (( n != 1 || rc != want )); then bad=1; fi
done
if (( bad )); then echo "P2 gọi lại: KHÔNG đạt"; exit 1; fi
if (( unsure )); then echo "P2 gọi lại: không kết luận (claude chưa gọi model)"; exit 3; fi
echo "P2 gọi lại: đạt"
