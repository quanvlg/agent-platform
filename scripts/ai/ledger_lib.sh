#!/usr/bin/env bash
# Dùng chung cho ledger.sh và reconcile.sh. Chỉ để `source`, không chạy trực tiếp.

# month_of <giây epoch>: in YYYY-MM theo UTC.
month_of() { date -u -d "@$1" +%Y-%m 2>/dev/null || date -u -r "$1" +%Y-%m; }

# decode_ledger <json của contents API>: đặt $sha và $old; lỗi nếu nội dung không dùng được.
# content rỗng chỉ hợp lệ khi size là 0 (file trên 1 MB trả encoding "none", content rỗng).
# shellcheck disable=SC2034  # sha, old dùng ở script source file này
decode_ledger() {
  local b64
  # Không dùng gsub: thời gian của nó tăng theo bình phương số dòng, sổ gần 1 MB mất hơn một phút.
  b64="$(jq -er 'select(.encoding == "base64") | .content // "" | split("\n") | join("")' <<<"$1" 2>/dev/null)" || return 1
  if [[ -z "$b64" ]]; then
    [[ "$(jq -r .size <<<"$1")" == 0 ]] || return 1
  fi
  (( ${#b64} % 4 == 0 )) && [[ "$b64" =~ ^[A-Za-z0-9+/]*={0,2}$ ]] || return 1
  old="$(base64 -d <<<"$b64")" || return 1
  sha="$(jq -r .sha <<<"$1")"
}
