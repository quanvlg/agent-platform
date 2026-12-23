#!/usr/bin/env bats
# check_setup.sh. `gh` được thay bằng hàm đọc file JSON giả theo endpoint; chỉ cho phép GET.

setup() {
  ROOT="$BATS_TEST_DIRNAME/../.."
  export API="$BATS_TEST_TMPDIR/api"
  mkdir -p "$API"
  gh() {
    [[ "$1" == api ]] || return 99
    shift
    local endpoint="" arg
    for arg in "$@"; do
      case "$arg" in
        --paginate) ;;
        -*) echo "gh giả: cờ không được phép $arg" >&2; return 99 ;;
        *) endpoint="$arg" ;;
      esac
    done
    local key
    key=$(printf '%s' "${endpoint%%\?*}" | tr '/' '_')
    if [[ -f "$API/$key.403" ]]; then
      echo "gh: Resource not accessible (HTTP 403)" >&2; return 1
    fi
    [[ -f "$API/$key" ]] || { echo "gh: Not Found (HTTP 404)" >&2; return 1; }
    cat "$API/$key"
  }
  export -f gh

  put repos_o_r_environments '{"total_count":2,"environments":[
    {"name":"ai-publish","deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}},
    {"name":"ai-agent","deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}]}'
  for e in ai-publish ai-agent; do
    put "repos_o_r_environments_${e}_deployment-branch-policies" \
      '{"total_count":1,"branch_policies":[{"name":"main","type":"branch"}]}'
  done
  put repos_o_r_environments_ai-publish_secrets \
    '{"total_count":2,"secrets":[{"name":"APP_CLIENT_ID"},{"name":"APP_PRIVATE_KEY"}]}'
  put repos_o_r_environments_ai-agent_secrets \
    '{"total_count":4,"secrets":[{"name":"TS_OAUTH_CLIENT_ID"},{"name":"TS_OAUTH_SECRET"},
      {"name":"OMNIROUTE_HEALTH_URL"},{"name":"OMNIROUTE_BASE_URL"}]}'
  put repos_o_r_actions_secrets '{"total_count":0,"secrets":[]}'
  put repos_o_r_actions_variables '{"total_count":2,"variables":[
    {"name":"AI_ENABLED","value":"true"},{"name":"KHAC","value":"http://noi-bo.invalid:9"}]}'
  put repos_o_r_git_ref_heads_ledger '{"ref":"refs/heads/ledger"}'
  put repos_o_r_rules_branches_main '[{"type":"pull_request"},{"type":"required_status_checks"},
    {"type":"non_fast_forward"},{"type":"deletion"}]'
}

put() { printf '%s' "$2" > "$API/$1"; }

check() { run /bin/bash "$ROOT/scripts/admin/check_setup.sh" o/r; }

# Đúng một dòng FAIL, thuộc mục đã cho.
only_fail() {
  [ "$status" -eq 1 ]
  [ "$(grep -c '^FAIL ' <<<"$output")" -eq 1 ]
  [ "$(grep -c '^PASS ' <<<"$output")" -eq 6 ]
  grep -q "^FAIL $1" <<<"$output"
}

@test "đủ hết: 7 dòng PASS, thoát 0" {
  check
  [ "$status" -eq 0 ]
  [ "$(grep -c '^PASS ' <<<"$output")" -eq 7 ]
  [ "$(wc -l <<<"$output")" -eq 7 ]
}

@test "không in giá trị biến" {
  check
  [ "$status" -eq 0 ]
  run grep -F noi-bo.invalid <<<"$output"
  [ "$status" -eq 1 ]
}

@test "thiếu environment" {
  put repos_o_r_environments '{"total_count":1,"environments":[
    {"name":"ai-publish","deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}]}'
  check
  [ "$status" -eq 1 ]
  grep -q '^FAIL environment: .*ai-agent' <<<"$output"
}

@test "thiếu một secret" {
  put repos_o_r_environments_ai-agent_secrets '{"total_count":3,"secrets":[{"name":"TS_OAUTH_SECRET"},
    {"name":"OMNIROUTE_HEALTH_URL"},{"name":"OMNIROUTE_BASE_URL"}]}'
  check
  only_fail "secret environment:.*ai-agent thiếu TS_OAUTH_CLIENT_ID;"
}

@test "thiếu secret địa chỉ OmniRoute" {
  put repos_o_r_environments_ai-agent_secrets \
    '{"total_count":2,"secrets":[{"name":"TS_OAUTH_CLIENT_ID"},{"name":"TS_OAUTH_SECRET"}]}'
  check
  only_fail "secret environment:.*ai-agent thiếu OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL"
}

@test "địa chỉ OmniRoute còn là biến repo hoặc secret cấp repo: phải xoá, không in giá trị" {
  for n in OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL; do
    setup
    put repos_o_r_actions_variables '{"total_count":2,"variables":[
      {"name":"AI_ENABLED","value":"true"},{"name":"'"$n"'","value":"http://noi-bo.invalid:9"}]}'
    check
    only_fail "biến:.*phải xoá $n" || return 1
    [[ "$output" != *noi-bo* ]] || return 1
    setup
    put repos_o_r_actions_secrets '{"total_count":1,"secrets":[{"name":"'"$n"'"}]}'
    check
    only_fail "secret cấp repo:.*$n" || return 1
  done
}

@test "mỗi secret trong sáu tên nằm ở cấp repo đều bị bắt" {
  for n in APP_CLIENT_ID APP_PRIVATE_KEY TS_OAUTH_CLIENT_ID TS_OAUTH_SECRET OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL; do
    put repos_o_r_actions_secrets '{"total_count":1,"secrets":[{"name":"'"$n"'"}]}'
    check
    only_fail "secret cấp repo: phải xoá $n$" || return 1
  done
}

@test "environment mở cho mọi nhánh" {
  put repos_o_r_environments '{"total_count":2,"environments":[
    {"name":"ai-publish","deployment_branch_policy":null},
    {"name":"ai-agent","deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}]}'
  check
  only_fail "nhánh deploy:.*ai-publish"
}

@test "environment theo protected branches không được tính là chỉ main" {
  put repos_o_r_environments '{"total_count":2,"environments":[
    {"name":"ai-publish","deployment_branch_policy":{"protected_branches":true,"custom_branch_policies":false}},
    {"name":"ai-agent","deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}]}'
  check
  only_fail "nhánh deploy:.*ai-publish"
}

@test "environment cho thêm nhánh ngoài main" {
  put repos_o_r_environments_ai-agent_deployment-branch-policies \
    '{"total_count":2,"branch_policies":[{"name":"main","type":"branch"},{"name":"dev","type":"branch"}]}'
  check
  only_fail "nhánh deploy:.*ai-agent"
}

@test "policy tên main nhưng là tag" {
  put repos_o_r_environments_ai-agent_deployment-branch-policies \
    '{"total_count":1,"branch_policies":[{"name":"main","type":"tag"}]}'
  check
  only_fail "nhánh deploy:.*ai-agent"
}

@test "secret nằm ở cấp repo" {
  put repos_o_r_actions_secrets '{"total_count":1,"secrets":[{"name":"APP_PRIVATE_KEY"}]}'
  check
  only_fail "secret cấp repo:.*APP_PRIVATE_KEY"
}

@test "secret cấp repo ở trang thứ hai vẫn bị bắt" {
  put repos_o_r_actions_secrets \
    '{"total_count":2,"secrets":[{"name":"KHAC"}]}{"total_count":2,"secrets":[{"name":"APP_CLIENT_ID"}]}'
  check
  only_fail "secret cấp repo:.*APP_CLIENT_ID"
}

@test "thiếu biến" {
  put repos_o_r_actions_variables '{"total_count":1,"variables":[{"name":"KHAC","value":"x"}]}'
  check
  only_fail "biến:.*thiếu AI_ENABLED"
}

@test "thiếu nhánh ledger" {
  rm "$API/repos_o_r_git_ref_heads_ledger"
  check
  only_fail "nhánh ledger"
}

@test "thiếu một loại rule" {
  put repos_o_r_rules_branches_main '[{"type":"pull_request"},{"type":"required_status_checks"},{"type":"deletion"}]'
  check
  only_fail "rule main:.*non_fast_forward"
}

@test "API 403 thành FAIL, không thành PASS" {
  touch "$API/repos_o_r_actions_secrets.403"
  check
  only_fail "secret cấp repo:.*403"
}

@test "JSON sai, rỗng hoặc sai dạng thành FAIL" {
  for body in '{hỏng' '' '{"message":"x"}'; do
    put repos_o_r_actions_secrets "$body"
    check
    only_fail "secret cấp repo"
  done
}

@test "sai tham số thì thoát 2" {
  run /bin/bash "$ROOT/scripts/admin/check_setup.sh"
  [ "$status" -eq 2 ]
  run /bin/bash "$ROOT/scripts/admin/check_setup.sh" 'o/r/x'
  [ "$status" -eq 2 ]
}
