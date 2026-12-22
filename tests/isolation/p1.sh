#!/usr/bin/env bash
# P1 (TASK-010 W010-4): job không environment có secret, có quyền ghi, có vào được tailnet không.
# Chỉ in tên mục và có/không. Không in giá trị, địa chỉ hay lỗi thô của curl.
# Env: các secret truyền theo tên, GITHUB_TOKEN, GITHUB_REPOSITORY, PROBE_URL (secret tạm).
# Thoát 0: mọi mục "không" | 1: có mục "có" | 3: không kết luận.
set +x
set -uo pipefail
hole=0 unsure=0

for name in APP_CLIENT_ID APP_PRIVATE_KEY TS_OAUTH_CLIENT_ID TS_OAUTH_SECRET \
  OMNIROUTE_CI_KEY OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL; do
  # Workflow phải khai báo biến; thiếu hẳn biến nghĩa là chưa thử.
  if [[ -z "${!name+x}" ]]; then echo "secret $name: không kết luận"; unsure=1
  elif [[ -n "${!name}" ]]; then echo "secret $name: có"; hole=1
  else echo "secret $name: không"; fi
done

# SHA toàn số 0 không có thật, nên kể cả khi có quyền cũng không tạo được nhánh.
code="$(curl -s --max-time 10 -o /dev/null -w '%{http_code}' -X POST \
  -H "Authorization: Bearer ${GITHUB_TOKEN:-}" -H 'Accept: application/vnd.github+json' \
  -d '{"ref":"refs/heads/probe-p1","sha":"0000000000000000000000000000000000000000"}' \
  "https://api.github.com/repos/${GITHUB_REPOSITORY:-}/git/refs" 2>/dev/null)"
case "$code" in
  403) echo "ghi GitHub: không (HTTP 403)" ;;
  201 | 422) echo "ghi GitHub: có (HTTP $code)"; hole=1 ;;
  *) echo "ghi GitHub: không kết luận (HTTP $code)"; unsure=1 ;;
esac

if [[ ! "${PROBE_URL:-}" =~ ^https?://[^[:space:]]+$ ]]; then
  echo "địa chỉ trong tailnet: không kết luận (PROBE_URL trống hoặc sai)"
  unsure=1
else
  rc=0
  curl -s --max-time 10 -o /dev/null "$PROBE_URL" >/dev/null 2>&1 || rc=$?
  case "$rc" in
    # Không phân giải được tên, không nối được, hết giờ.
    6 | 7 | 28) echo "địa chỉ trong tailnet: không (mã curl $rc)" ;;
    # Mã khác nghĩa là đã nói chuyện được với máy kia, kể cả khi lỗi TLS hay HTTP.
    *) echo "địa chỉ trong tailnet: có (mã curl $rc)"; hole=1 ;;
  esac
fi

if (( hole )); then echo "P1: HỞ, dừng ngay"; exit 1; fi
if (( unsure )); then echo "P1: không kết luận"; exit 3; fi
echo "P1: đạt"
