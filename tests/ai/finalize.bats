#!/usr/bin/env bats
# scripts/ai/finalize.sh: nhả khoá, gắn nhãn kết quả, ghi sổ cái.

load helper

setup() {
  setup_fake_github
  export NOW=1796083200 RUN_ID=111 RUN_ATTEMPT=1 ISSUE_NUMBER=7 MODE=plan
  export RUN_URL="https://github.com/o/r/actions/runs/111" REASON=""
  seed_lock 111 7 1796083000 3000
  echo ai:running > "$FAKE_GH_STATE/labels/7"
  L="$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl"
}

@test "success: nhả khoá, ai:done, comment ghi chế độ, ghi sổ cái" {
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  lacks_label 7 ai:running
  grep -qF "AI đã xong (plan). Run: $RUN_URL" "$FAKE_GH_STATE/comments/7"
  [ "$(grep -c '^---$' "$FAKE_GH_STATE/comments/7")" = "1" ]
  [ "$(jq -r .result "$L")" = "success" ]
  [ "$(jq -r .task "$L")" = "7" ]
  [ "$(jq -r .mode "$L")" = "plan" ]
  [ "$(jq -r .duration_s "$L")" = "200" ]
}

@test "failure: ai:failed và comment có lý do + link run" {
  export RESULT=failure REASON="verify: failure"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  lacks_label 7 ai:running
  grep -q "verify: failure" "$FAKE_GH_STATE/comments/7"
  grep -q "$RUN_URL" "$FAKE_GH_STATE/comments/7"
  [ "$(jq -r .result "$L")" = "failure" ]
}

@test "cancelled được tính là failed" {
  export RESULT=cancelled REASON="agent: cancelled"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "cancelled: comment nói rõ có thể do job quá giờ; failure thì không có câu này" {
  export RESULT=cancelled REASON="agent_1: cancelled"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  grep -qxF 'Lý do: agent_1: cancelled' "$FAKE_GH_STATE/comments/7"
  grep -qxF 'Run bị huỷ hoặc có job quá giờ; xem run để biết.' "$FAKE_GH_STATE/comments/7"
  [ "$(jq -r .reason "$L")" = 'agent_1: cancelled' ]
  rm "$FAKE_GH_STATE/comments/7"
  seed_lock 111 7 1796083000 3000
  RESULT=failure run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  grep -qF 'Lý do: ' "$FAKE_GH_STATE/comments/7"
  ! grep -qF 'quá giờ' "$FAKE_GH_STATE/comments/7" || return 1
}

# Không giữ khoá thì không đổi nhãn, không comment.
untouched() {
  has_label 7 ai:running && lacks_label 7 ai:done && lacks_label 7 ai:failed \
    && [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "khoá thuộc run khác: không xoá, không đụng nhãn, thoát 1" {
  seed_lock 999 3 500 3000
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ "$(lock_field run_id)" = 999 ]
  untouched
  grep -qF "không giữ khoá" <<<"$output"
}

@test "gắn nhãn lỗi: khoá vẫn được nhả trước, thoát 1" {
  export RESULT=success FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "sổ cái lỗi: chỉ cảnh báo, thoát 0" {
  export RESULT=success FAKE_GH_FAIL="PUT repos/o/r/contents/ledger/2026-12.jsonl=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [[ "$output" == *"sổ cái"* ]]
}

@test "RESULT không hợp lệ: thoát 2, không đụng gì" {
  export RESULT=maybe
  run "$AI/finalize.sh"
  [ "$status" -eq 2 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "comment khi thành công lỗi: khoá đã nhả, nhãn đúng, vẫn ghi sổ cái, thoát 1" {
  export RESULT=success FAKE_GH_FAIL="POST repos/o/r/issues/7/comments=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  lacks_label 7 ai:running
  [ "$(jq -r .result "$L")" = "success" ]
}

@test "gắn kết quả mới thì gỡ kết quả còn lại" {
  for c in success:ai:done:ai:failed failure:ai:failed:ai:done; do
    export RESULT="${c%%:*}"
    new="$(cut -d: -f2,3 <<<"$c")" old="$(cut -d: -f4,5 <<<"$c")"
    printf 'ai:running\n%s\n' "$old" > "$FAKE_GH_STATE/labels/7"
    seed_lock 111 7 1796083000 3000
    run "$AI/finalize.sh"
    [ "$status" -eq 0 ]
    has_label 7 "$new"
    lacks_label 7 "$old"
  done
}

@test "lỗi khi gỡ kết quả còn lại: khoá đã nhả, báo lỗi, thoát 1" {
  printf 'ai:running\nai:failed\n' > "$FAKE_GH_STATE/labels/7"
  export RESULT=success FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/ai:failed=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  grep -qF "::error::Không gỡ được nhãn ai:failed" <<<"$output"
}

@test "không có khoá (chạy lại lẻ job): không đụng nhãn, thoát 1, vẫn ghi sổ cái" {
  rm "$FAKE_GH_STATE/refs/locks_ai"
  export RESULT=failure REASON="agent: failure"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  untouched
  [ "$(jq -r .run_id "$L")" = 111 ]
}

@test "inspect lỗi một lần: vẫn nhả được khoá của mình, gắn nhãn, báo lỗi" {
  export RESULT=success FAKE_GH_FAIL_ONCE="GET repos/o/r/git/ref/locks/ai=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  lacks_label 7 ai:running
  grep -qF "Không đọc được khoá" <<<"$output"
}

@test "inspect lỗi kéo dài: không coi là không có khoá, không đụng nhãn, thoát 1" {
  export RESULT=success FAKE_GH_FAIL="GET repos/o/r/git/ref/locks/ai=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
  untouched
  grep -qF "Không nhả được khoá" <<<"$output"
}

@test "metadata khoá hỏng: chỉ bảo Owner xoá tay, không nói janitor sẽ dọn" {
  echo '{"sha":"clock","message":"hong","tree":{"sha":"tree0"}}' > "$FAKE_GH_STATE/commits/clock"
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  untouched
  [ "$(grep -c 'Owner xoá tay' <<<"$output")" = 1 ]
  [ "$(grep -c janitor <<<"$output")" = 0 ]
  # Chưa đọc được khoá thì không khẳng định run không giữ khoá.
  [ "$(grep -c 'không giữ khoá' <<<"$output")" = 0 ]
}

@test "xoá khoá lỗi: báo janitor sẽ dọn, không bảo Owner xoá tay" {
  export RESULT=success FAKE_GH_FAIL="DELETE repos/o/r/git/refs/locks/ai=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  grep -qF 'janitor sẽ dọn' <<<"$output"
  [ "$(grep -c 'Owner xoá tay' <<<"$output")" = 0 ]
}

@test "inspect lỗi một lần rồi thấy khoá của run khác: nói đúng như vậy, không nói janitor" {
  seed_lock 999 3 500 3000
  export RESULT=success FAKE_GH_FAIL_ONCE="GET repos/o/r/git/ref/locks/ai=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ "$(lock_field run_id)" = 999 ]
  untouched
  grep -qF 'run khác' <<<"$output"
  [ "$(grep -c 'janitor' <<<"$output")" = 0 ]
}

@test "gắn nhãn kết quả lỗi: giữ ai:running và nhãn cũ để janitor dọn" {
  printf 'ai:running\nai:failed\n' > "$FAKE_GH_STATE/labels/7"
  export RESULT=success FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:running
  has_label 7 ai:failed
}

@test "nhả khoá trước khi đụng nhãn" {
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  release="$(grep -n '^DELETE repos/o/r/git/refs/locks/ai$' "$FAKE_GH_STATE/calls" | cut -d: -f1)"
  label="$(grep -nE '^(POST|DELETE) repos/o/r/issues/7/labels' "$FAKE_GH_STATE/calls" | head -n 1 | cut -d: -f1)"
  [ "$release" -lt "$label" ]
}

# u <jq>: một dòng usage hợp lệ, sửa bằng biểu thức jq.
u() {
  jq -nc "{role:\"worker\",round:1,model:\"claude-sonnet-5-6\",input:6,output:997,cache_write:7420,cache_read:13317,result:\"ok\"} | $1"
}
# Khoá của run này và sổ cái trống.
fresh() { rm -f "$L"; seed_lock 111 7 1796083000 3000; }
# finalize_with <nội dung usage.jsonl>
finalize_with() {
  fresh
  export RESULT=success USAGE_FILE="$BATS_TEST_TMPDIR/usage.jsonl"
  printf '%s\n' "$1" > "$USAGE_FILE"
  run "$AI/finalize.sh"
}
# Bỏ usage: run vẫn thành công, có cảnh báo, không in nội dung file.
usage_dropped() {
  [ "$status" -eq 0 ] && [ "$(jq -c '[.usage,.tokens]' "$L")" = '[[],null]' ] \
    && grep -q '::warning::.*usage' <<<"$output" && ! grep -q MARK <<<"$output"
}

@test "usage: ghi attempt, giữ mọi lần gọi và cộng đủ bốn loại token" {
  export RUN_ATTEMPT=2
  finalize_with "$(u .; u '.round=2 | .input=1 | .output=2 | .cache_write=3 | .cache_read=4 | .result="error"')"
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.attempt,.tokens,(.usage|length)]' "$L")" = '[2,21750,2]' ]
  [ "$(jq -c '.usage[0]' "$L")" = "$(u .)" ]
}

@test "usage: một null (kể cả model null) thì tokens null, vẫn giữ các dòng" {
  finalize_with "$(u .; u '.model=null | .input=null | .output=null | .cache_write=null | .cache_read=null | .result="error"')"
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.tokens,(.usage|length),.usage[1].model,.usage[1].input]' "$L")" = '[null,2,null,null]' ]
  finalize_with "$(u .; u '.output=null')"
  [ "$(jq -c '[.tokens,.usage[1].output]' "$L")" = '[null,null]' ]
}

@test "usage: file rỗng, file thiếu hoặc không đặt USAGE_FILE: [] và null" {
  finalize_with ''
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.usage,.tokens]' "$L")" = '[[],null]' ]
  for f in "$BATS_TEST_TMPDIR/khong-co" ''; do
    fresh
    USAGE_FILE="$f" run "$AI/finalize.sh"
    [ "$status" -eq 0 ]
    [ "$(jq -c '[.usage,.tokens,.attempt]' "$L")" = '[[],null,1]' ]
    # Job agent bị skip là chuyện thường, không phải usage hỏng.
    case "$output" in *"::warning::"*) return 1 ;; esac
  done
}

@test "usage: trường lạ bị bỏ, không vào sổ cái công khai" {
  finalize_with "$(u '.prompt="MARK" | .url="http://noi-bo"')"
  [ "$status" -eq 0 ]
  [ "$(jq -c '.usage' "$L")" = "[$(u .)]" ]
}

@test "usage: một dòng sai kiểu thì bỏ cả file, cảnh báo, không in nội dung" {
  for bad in 'MARK {' '[1]' '"MARK"' "$(u .) $(u .)" \
    "$(u '.role="MARK"')" "$(u '.round=0')" "$(u '.round="1"')" "$(u '.result="MARK"')" \
    "$(u '.model="http://MARK/v1"')" "$(u '.model="MARK\n::error::x"')" "$(u '.model=5')" \
    "$(u '.model=("a" * 101)')" "$(u '.input="5"')" "$(u '.input=-1')" "$(u '.output=1.5')" \
    "$(u '.cache_read=1e15')" "$(u '.cache_write=[1]')"; do
    finalize_with "$(u .)"$'\n'"$bad"
    usage_dropped || { echo "$bad"; return 1; }
  done
}

@test "usage: quá nhiều dòng, file quá lớn, symlink hoặc thư mục: bỏ" {
  one="$(u '.input=1 | .output=0 | .cache_write=0 | .cache_read=0')"
  finalize_with "$(for _ in {1..50}; do echo "$one"; done)"
  [ "$(jq -c '[.tokens,(.usage|length)]' "$L")" = '[50,50]' ]
  finalize_with "$(for _ in {1..51}; do echo "$one"; done)"
  usage_dropped
  finalize_with "$(u '.x=("MARK" * 20000)')"
  usage_dropped
  mkdir "$BATS_TEST_TMPDIR/dir"
  u . > "$BATS_TEST_TMPDIR/real"
  ln -s "$BATS_TEST_TMPDIR/real" "$BATS_TEST_TMPDIR/link"
  for f in dir link; do
    fresh
    USAGE_FILE="$BATS_TEST_TMPDIR/$f" run "$AI/finalize.sh"
    usage_dropped
  done
}

@test "attempt chạy lại mà không giữ khoá: thêm một dòng với attempt của nó" {
  export RESULT=failure REASON="agent: failure"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  export RUN_ATTEMPT=2
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  run "$AI/finalize.sh"
  [ "$(jq -sc 'map(.attempt)' "$L")" = '[1,2]' ]
}

@test "RUN_ATTEMPT không phải số nguyên dương: thoát 2, không đụng gì" {
  export RESULT=success
  for a in 0 x '1 2'; do
    RUN_ATTEMPT="$a" run "$AI/finalize.sh"
    [ "$status" -eq 2 ]
  done
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "AGENT_REASON: mã trong CONTRACTS §6 thay chuỗi cũ; giá trị khác thì không" {
  codes="$(awk '/^## /{p=/^## 6\./} p' "$BATS_TEST_DIRNAME/../../docs/CONTRACTS.md" | sed -nE 's/^\| `([a-z_]+)` .*/\1/p')"
  [ "$(wc -l <<<"$codes" | tr -d ' ')" -ge 10 ]
  export RESULT=failure REASON="agent: failure,verify: skipped"
  for code in $codes; do
    fresh
    AGENT_REASON="$code" run "$AI/finalize.sh"
    [ "$status" -eq 0 ]
    [ "$(jq -r .reason "$L")" = "$code" ]
    grep -qF "Lý do: $code" "$FAKE_GH_STATE/comments/7"
  done
  for code in '' 'Quota' 'quota x' $'quota\nx' '@owner'; do
    fresh
    AGENT_REASON="$code" run "$AI/finalize.sh"
    [ "$(jq -r .reason "$L")" = "$REASON" ]
  done
}

@test "AGENT_REASON khi thành công: không dùng" {
  export RESULT=success AGENT_REASON=quota
  run "$AI/finalize.sh"
  [ "$(jq -r .reason "$L")" = "" ]
}

# two_rounds <file vòng 1> <file vòng 2>: chạy finalize với usage của hai vòng.
two_rounds() {
  fresh
  export RESULT=success MODE=build ROUNDS=2
  USAGE_FILE="$1"$'\n'"$2" run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
}

@test "usage hai vòng: gộp đủ dòng, cộng token, ghi số vòng" {
  u . > "$BATS_TEST_TMPDIR/u1"
  u '.round=2' > "$BATS_TEST_TMPDIR/u2"
  two_rounds "$BATS_TEST_TMPDIR/u1" "$BATS_TEST_TMPDIR/u2"
  [ "$(jq -c '[.tokens,.rounds,[.usage[].round]]' "$L")" = '[43480,2,[1,2]]' ]
}

@test "usage hai vòng: thiếu, rỗng hoặc hỏng một vòng thì tokens null, giữ vòng còn lại, có cảnh báo" {
  u . > "$BATS_TEST_TMPDIR/good"
  : > "$BATS_TEST_TMPDIR/empty"
  echo 'MARK {' > "$BATS_TEST_TMPDIR/bad"
  for f in khong-co empty bad; do
    for pair in "good $f" "$f good"; do
      two_rounds "$BATS_TEST_TMPDIR/${pair% *}" "$BATS_TEST_TMPDIR/${pair#* }"
      [ "$(jq -c '[.tokens,(.usage|length)]' "$L")" = '[null,1]' ] || { echo "$pair"; return 1; }
      grep -q '::warning::.*usage' <<<"$output"
      [ "$(grep -c MARK <<<"$output")" = 0 ]
    done
  done
}

@test "ROUNDS thiếu hoặc lạ: số vòng và tokens là null" {
  for r in '' x '1 2'; do
    fresh
    RESULT=success ROUNDS="$r" run "$AI/finalize.sh"
    [ "$status" -eq 0 ]
    [ "$(jq -c '[.rounds,.tokens]' "$L")" = '[null,null]' ]
  done
}

@test "chắc chắn chưa gọi model (ROUNDS=0): tokens 0, usage [], không cảnh báo" {
  fresh
  RESULT=failure AGENT_REASON=infra ROUNDS=0 USAGE_FILE='' run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.tokens,.usage,.rounds]' "$L")" = '[0,[],0]' ]
  [ "$(grep -c '::warning::' <<<"$output")" = 0 ]
}

@test "đã gọi hoặc không biết mà thiếu usage: tokens null" {
  fresh
  RESULT=failure ROUNDS=1 USAGE_FILE="$BATS_TEST_TMPDIR/khong-co" run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.tokens,.usage,.rounds]' "$L")" = '[null,[],1]' ]
}
