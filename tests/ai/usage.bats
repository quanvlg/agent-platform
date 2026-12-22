#!/usr/bin/env bats
# scripts/ai/usage.sh: đổi kết quả `claude -p --output-format json` thành dòng token.

setup() {
  U="$BATS_TEST_DIRNAME/../../scripts/ai/usage.sh"
  F="$BATS_TEST_DIRNAME/fixtures/claude"
}

@test "một model: một dòng gọn đúng thứ tự trường" {
  run "$U" worker 1 "$F/one-model.json"
  [ "$status" -eq 0 ]
  [ "$output" = '{"role":"worker","round":1,"model":"claude-sonnet-5-6","input":6,"output":997,"cache_write":7420,"cache_read":13317,"result":"ok"}' ]
}

@test "hai model: mỗi model một dòng" {
  run "$U" boss 2 "$F/two-models.json"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 2 ]
  [ "$(jq -r .model <<<"${lines[0]}")" = claude-opus-5-6 ]
  [ "$(jq -c '[.role,.round,.model,.input,.output,.cache_write,.cache_read]' <<<"${lines[1]}")" = '["boss",2,"claude-haiku-5-5",2000,50,0,0]' ]
}

@test "thiếu số liệu hoặc không phải số: ghi null, không ghi 0" {
  run "$U" worker 1 "$F/missing-output.json"
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.input,.output,.cache_write,.cache_read]' <<<"$output")" = '[6,null,null,0]' ]
}

@test "is_error true: result là error" {
  run "$U" worker 1 "$F/is-error.json"
  [ "$status" -eq 0 ]
  [ "$(jq -r .result <<<"$output")" = error ]
}

@test "không có modelUsage: vẫn một dòng, model và token là null" {
  run "$U" worker 1 "$F/no-usage.json"
  [ "$status" -eq 0 ]
  [ "$output" = '{"role":"worker","round":1,"model":null,"input":null,"output":null,"cache_write":null,"cache_read":null,"result":"error"}' ]
}

@test "file không phải JSON, rỗng, không phải object hoặc không tồn tại: thoát 1, không in dòng" {
  for body in 'not json' '' '[1]' '{} {}'; do
    printf '%s' "$body" > "$BATS_TEST_TMPDIR/x.json"
    run "$U" worker 1 "$BATS_TEST_TMPDIR/x.json"
    [ "$status" -eq 1 ]
    case "$output" in *'"role"'*) return 1 ;; esac
  done
  run "$U" worker 1 "$BATS_TEST_TMPDIR/khong-co.json"
  [ "$status" -eq 1 ]
}

@test "vai trò lạ, round sai hoặc thiếu tham số: thoát 2" {
  run "$U" admin 1 "$F/one-model.json"
  [ "$status" -eq 2 ]
  for r in 0 -1 x 01; do
    run "$U" worker "$r" "$F/one-model.json"
    [ "$status" -eq 2 ]
  done
  run "$U" worker 1
  [ "$status" -eq 2 ]
}
