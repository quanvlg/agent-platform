# Dùng chung cho tests/ai/*.bats: dựng repo giả o/r với nhánh main.
setup_fake_github() {
  export FAKE_GH_STATE="$BATS_TEST_TMPDIR/gh"
  mkdir -p "$FAKE_GH_STATE"/{refs,commits,perms,labels,comments,runs,files}
  export PATH="$BATS_TEST_DIRNAME/fixtures:$PATH"
  export REPO=o/r DEFAULT_BRANCH=main GH_TOKEN=fake LEDGER_RETRY_SLEEP=0
  echo cmain > "$FAKE_GH_STATE/refs/heads_main"
  echo '{"sha":"cmain","message":"init","tree":{"sha":"tree0"}}' > "$FAKE_GH_STATE/commits/cmain"
  AI="$BATS_TEST_DIRNAME/../../scripts/ai"
}

# lock_field <key>: đọc một trường trong metadata của khoá hiện tại.
lock_field() {
  local sha
  sha="$(cat "$FAKE_GH_STATE/refs/locks_ai")"
  jq -r --arg k "$1" '.message | fromjson | .[$k]' "$FAKE_GH_STATE/commits/$sha"
}

# seed_lock <run_id> <issue> <started_at> <ttl>: đặt sẵn một khoá.
seed_lock() {
  local msg
  msg=$(jq -nc --arg r "$1" --argjson i "$2" --argjson s "$3" --argjson t "$4" \
    '{run_id:$r, issue:$i, mode:"plan", started_at:$s, ttl:$t}')
  jq -nc --arg m "$msg" '{sha:"clock", message:$m, tree:{sha:"tree0"}}' > "$FAKE_GH_STATE/commits/clock"
  echo clock > "$FAKE_GH_STATE/refs/locks_ai"
}

has_label() { grep -qxF "$2" "$FAKE_GH_STATE/labels/$1" 2>/dev/null; }

# output_of <key>: giá trị key trong file GITHUB_OUTPUT.
output_of() { awk -F= -v k="$1" '$1==k {print substr($0, length(k)+2)}' "$GITHUB_OUTPUT" | tail -1; }

# Dùng thay cho `! has_label`: trong bats, dòng bắt đầu bằng `!` không làm test fail.
lacks_label() { ! has_label "$@"; }
