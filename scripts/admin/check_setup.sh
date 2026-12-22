#!/usr/bin/env bash
# Kiểm cài đặt repo sản phẩm, chỉ đọc (gh api GET). Dùng: check_setup.sh <owner/repo>
# Mỗi mục một dòng PASS/FAIL. Thoát 1 nếu có FAIL, 2 nếu sai tham số.
# Không in giá trị biến. Lỗi gọi API hoặc JSON lạ luôn thành FAIL.
set -euo pipefail

if (( $# != 1 )) || [[ ! "$1" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]]; then
  echo "Dùng: $0 <owner/repo>" >&2
  exit 2
fi
repo="$1"
envs="ai-publish ai-agent"
# Địa chỉ trong tailnet: phải là secret, vì Actions in biến repo ra log công khai.
addresses="OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL"

tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT

status=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1: $2"; status=1; }

# query <endpoint> <bộ lọc jq, nhận mảng các trang>
# Đặt $result; lỗi thì trả 1 và đặt $error.
query() {
  local endpoint="$1" filter="$2"
  result="" error=""
  if ! gh api --paginate "repos/$repo/$endpoint" >"$tmp/body" 2>"$tmp/err"; then
    error="lỗi API ($(head -n 1 "$tmp/err"))"
    return 1
  fi
  # Không in stderr của jq vì có thể chứa giá trị biến.
  if ! result=$(jq -rs "if length == 0 then error(\"rỗng\") else $filter end" "$tmp/body" 2>/dev/null); then
    error="phản hồi API không đúng dạng"
    return 1
  fi
}

# Lọc: nối trường mảng <$1> của mọi trang; thiếu trường là lỗi.
items() { echo "[.[] | .$1 | if type == \"array\" then .[] else error(\"dạng\") end]"; }

# missing <danh sách đang có, mỗi dòng một tên> <tên cần có...>
missing() {
  local have="$1" want out=""
  shift
  for want in "$@"; do
    grep -qxF -- "$want" <<<"$have" || out="$out $want"
  done
  echo "${out# }"
}

# 1, 2: environment và nhánh được deploy
env_error="" env_list=""
if query "environments?per_page=100" \
  "$(items environments) | .[] | \"\(.name) \(.deployment_branch_policy.custom_branch_policies == true and .deployment_branch_policy.protected_branches == false)\""; then
  env_list="$result"
else
  env_error="$error"
fi

if [[ -n "$env_error" ]]; then
  fail "environment" "$env_error"
  fail "nhánh deploy" "$env_error"
else
  # shellcheck disable=SC2086  # cố ý tách danh sách
  absent=$(missing "$(cut -d' ' -f1 <<<"$env_list")" $envs)
  if [[ -z "$absent" ]]; then pass "environment"; else fail "environment" "thiếu $absent"; fi

  bad=""
  for env in $envs; do
    if ! grep -qxF "$env true" <<<"$env_list"; then
      bad="$bad $env (thiếu hoặc không giới hạn theo danh sách nhánh);"
    elif ! query "environments/$env/deployment-branch-policies?per_page=100" \
      "$(items branch_policies) | map(\"\(.type // \"branch\"):\(.name)\") | . == [\"branch:main\"]"; then
      bad="$bad $env ($error);"
    elif [[ "$result" != true ]]; then
      bad="$bad $env (không phải chỉ main);"
    fi
  done
  if [[ -z "$bad" ]]; then pass "nhánh deploy"; else fail "nhánh deploy" "${bad# }"; fi
fi

# 3: secret trong environment
bad=""
for env in $envs; do
  case "$env" in
    ai-publish) want="APP_CLIENT_ID APP_PRIVATE_KEY" ;;
    ai-agent) want="TS_OAUTH_CLIENT_ID TS_OAUTH_SECRET OMNIROUTE_CI_KEY $addresses" ;;
  esac
  if query "environments/$env/secrets?per_page=100" "$(items secrets) | .[].name"; then
    # shellcheck disable=SC2086
    absent=$(missing "$result" $want)
    [[ -z "$absent" ]] || bad="$bad $env thiếu $absent;"
  else
    bad="$bad $env ($error);"
  fi
done
if [[ -z "$bad" ]]; then pass "secret environment"; else fail "secret environment" "${bad# }"; fi

# 4: secret không được nằm ở cấp repo
if query "actions/secrets?per_page=100" "$(items secrets) | .[].name"; then
  found=""
  for name in APP_CLIENT_ID APP_PRIVATE_KEY TS_OAUTH_CLIENT_ID TS_OAUTH_SECRET OMNIROUTE_CI_KEY $addresses; do
    if grep -qxF "$name" <<<"$result"; then found="$found $name"; fi
  done
  if [[ -z "$found" ]]; then pass "secret cấp repo"; else fail "secret cấp repo" "phải xoá${found}"; fi
else
  fail "secret cấp repo" "$error"
fi

# 5: biến (API này tối đa 30 mục một trang)
if query "actions/variables?per_page=30" "$(items variables) | .[].name"; then
  bad=""
  grep -qxF AI_ENABLED <<<"$result" || bad=" thiếu AI_ENABLED;"
  for name in $addresses; do
    if grep -qxF "$name" <<<"$result"; then bad="$bad phải xoá $name (đặt làm secret của ai-agent);"; fi
  done
  if [[ -z "$bad" ]]; then pass "biến"; else fail "biến" "${bad# }"; fi
else
  fail "biến" "$error"
fi

# 6: nhánh ledger
if ! query "git/ref/heads/ledger" '.[0].ref == "refs/heads/ledger"'; then
  fail "nhánh ledger" "$error"
elif [[ "$result" == true ]]; then
  pass "nhánh ledger"
else
  fail "nhánh ledger" "không tìm thấy"
fi

# 7: rule của main
if query "rules/branches/main?per_page=100" \
  '[.[] | if type == "array" then .[] else error("dạng") end] | .[].type'; then
  absent=$(missing "$result" pull_request required_status_checks non_fast_forward deletion)
  if [[ -z "$absent" ]]; then pass "rule main"; else fail "rule main" "thiếu $absent"; fi
else
  fail "rule main" "$error"
fi

exit "$status"
