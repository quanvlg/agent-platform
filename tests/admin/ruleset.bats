#!/usr/bin/env bats
# Ruleset và script áp ruleset. `gh` được thay bằng hàm ghi lại lời gọi.

setup() {
  ROOT="$BATS_TEST_DIRNAME/../.."
  export CALLS="$BATS_TEST_TMPDIR/calls" EXISTING=""
  : > "$CALLS"
  gh() {
    local method=GET endpoint="" input="" arg
    shift # api
    while (( $# )); do
      arg="$1"
      case "$arg" in
        -X) method="$2"; shift 2 ;;
        --input) input="$2"; shift 2 ;;
        --jq) shift 2 ;;
        *) endpoint="$arg"; shift ;;
      esac
    done
    if [[ "$method" == GET ]]; then
      printf '%s' "$EXISTING"
    else
      echo "$method $endpoint $(jq -r .name "$input")" >> "$CALLS"
    fi
  }
  export -f gh
}

@test "product: tạo cả hai ruleset" {
  run bash "$ROOT/scripts/admin/apply_ruleset.sh" o/r product
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$CALLS")" -eq 2 ]
  grep -qx "POST repos/o/r/rulesets main-protection" "$CALLS"
  grep -qx "POST repos/o/r/rulesets main-review" "$CALLS"
}

@test "platform: chỉ tạo một ruleset" {
  run bash "$ROOT/scripts/admin/apply_ruleset.sh" o/r platform
  [ "$status" -eq 0 ]
  [ "$(cat "$CALLS")" = "POST repos/o/r/rulesets main-protection" ]
}

@test "ruleset đã có thì cập nhật, không tạo trùng" {
  EXISTING=42 run bash "$ROOT/scripts/admin/apply_ruleset.sh" o/r platform
  [ "$status" -eq 0 ]
  [ "$(cat "$CALLS")" = "PUT repos/o/r/rulesets/42 main-protection" ]
}

@test "product: PR và CI không ai bypass được" {
  run jq -e '.bypass_actors == [] and ([.rules[].type] | contains(["pull_request","required_status_checks","non_fast_forward","deletion"]))' \
    "$ROOT/bootstrap/product/ruleset.json"
  [ "$status" -eq 0 ]
}

@test "product: chỉ admin bypass lượt duyệt, và chỉ qua PR" {
  run jq -e '.bypass_actors == [{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"pull_request"}]
    and [.rules[].type] == ["pull_request"]
    and .rules[0].parameters.require_code_owner_review
    and .rules[0].parameters.required_approving_review_count == 1' \
    "$ROOT/bootstrap/product/ruleset-review.json"
  [ "$status" -eq 0 ]
}

@test "bootstrap không chép file ruleset sang repo sản phẩm" {
  git init -q "$BATS_TEST_TMPDIR/p"
  run bash "$ROOT/scripts/admin/bootstrap_product.sh" o "$(printf 'a%.0s' {1..40})" "$BATS_TEST_TMPDIR/p"
  [ "$status" -eq 0 ]
  run find "$BATS_TEST_TMPDIR/p" -name 'ruleset*.json'
  [ -z "$output" ]
}
