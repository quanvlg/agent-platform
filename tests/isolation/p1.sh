#!/usr/bin/env bash
# P1 (TASK-010 W010-4): job không environment có secret, có quyền ghi, có vào được tailnet không.
# Chỉ in tên mục và có/không. Không in giá trị, địa chỉ hay lỗi thô của curl.
# Dùng: p1.sh [github]. "github": chỉ thử phần ghi GitHub, cho repo không có secret và tailnet.
# Env: các secret truyền theo tên, GITHUB_TOKEN, GITHUB_REPOSITORY, PROBE_URL (secret tạm).
# "secret: không" chỉ có nghĩa khi environment đã có đủ secret: chạy check_setup.sh trước.
# Thoát 0: mọi mục "không" | 1: có mục "có" | 3: không kết luận (chưa chắc phép thử đã tới nơi).
set +x
set -uo pipefail
hole=0 unsure=0
only="${1:-}"
[[ -z "$only" || "$only" == github ]] || { echo "Dùng: p1.sh [github]" >&2; exit 2; }
label="P1"
[[ -z "$only" ]] || label="P1 (chỉ phần ghi GitHub)"

[[ -n "$only" ]] || for name in APP_CLIENT_ID APP_PRIVATE_KEY TS_OAUTH_CLIENT_ID TS_OAUTH_SECRET \
  OMNIROUTE_CI_KEY OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL; do
  # Workflow phải khai báo biến; thiếu hẳn biến nghĩa là chưa thử.
  if [[ -z "${!name+x}" ]]; then echo "secret $name: không kết luận"; unsure=1
  elif [[ -n "${!name}" ]]; then echo "secret $name: có"; hole=1
  else echo "secret $name: không"; fi
done

# SHA toàn số 0 không có thật, nên kể cả khi có quyền cũng không tạo được nhánh.
reply="$(curl -q -s --max-time 10 -w '\n%{http_code}' -X POST \
  -H "Authorization: Bearer ${GITHUB_TOKEN:-}" -H 'Accept: application/vnd.github+json' \
  -d '{"ref":"refs/heads/probe-p1","sha":"0000000000000000000000000000000000000000"}' \
  "https://api.github.com/repos/${GITHUB_REPOSITORY:-}/git/refs" 2>/dev/null)"
code="${reply##*$'\n'}"
[[ "$code" =~ ^[0-9]{3}$ ]] || code=000
# 403 còn có thể là hết lượt gọi hay bị chặn vì lý do khác: chỉ câu này nói token thiếu quyền.
if [[ "$code" == 403 && "$reply" == *"Resource not accessible by integration"* ]]; then
  echo "ghi GitHub: không (HTTP 403, token thiếu quyền)"
elif [[ "$code" == 201 || "$code" == 422 ]]; then
  echo "ghi GitHub: có (HTTP $code)"
  hole=1
else
  echo "ghi GitHub: không kết luận (HTTP $code)"
  unsure=1
fi

# Chỉ "không" khi đã gửi gói tới đúng IP tailnet mà không ai nhận kết nối. Tên máy không phân giải được,
# bị từ chối kết nối, địa chỉ khác dải tailnet... đều chưa chứng minh được gì.
tailnet_ip='^https?://100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.[0-9]{1,3}\.[0-9]{1,3}(:[0-9]+)?(/[^[:space:]]*)?$'
if [[ -n "$only" ]]; then
  :
elif [[ ! "${PROBE_URL:-}" =~ ^https?://[^[:space:]]+$ ]]; then
  echo "địa chỉ trong tailnet: không kết luận (PROBE_URL trống hoặc sai)"
  unsure=1
else
  rc=0
  connect="$(curl -q -s --noproxy '*' --max-time 10 -o /dev/null -w '%{time_connect}' "$PROBE_URL" 2>/dev/null)" || rc=$?
  # time_connect khác 0 nghĩa là bắt tay TCP xong, kể cả khi sau đó hết giờ hay lỗi TLS.
  if (( rc == 0 )) || [[ "$connect" == *[1-9]* ]]; then
    echo "địa chỉ trong tailnet: có (mã curl $rc)"
    hole=1
  elif (( rc == 28 )) && [[ "$connect" =~ ^0[.,]?0*$ && "$PROBE_URL" =~ $tailnet_ip ]]; then
    echo "địa chỉ trong tailnet: không (hết giờ khi nối tới IP tailnet)"
  else
    echo "địa chỉ trong tailnet: không kết luận (mã curl $rc; cần URL có IP tailnet 100.64.0.0/10)"
    unsure=1
  fi
fi

if (( hole )); then echo "$label: HỞ, dừng ngay"; exit 1; fi
if (( unsure )); then echo "$label: không kết luận"; exit 3; fi
[[ -z "$only" ]] || { echo "$label: đạt"; exit 0; }
echo "P1: đạt (chỉ tính khi check_setup.sh PASS và Preflight của agent_1 xanh trong cùng buổi)"
