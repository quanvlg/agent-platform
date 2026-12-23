#!/usr/bin/env bats
# scripts/ai/pr.sh: tìm hoặc tạo PR.

load helper

P=$(printf 'a%.0s' $(seq 64))
B=$(printf 'b%.0s' $(seq 40))
MARK="<!-- ai-patch:$P base:$B -->"

setup() {
  setup_fake_github
  export PR_AUTHOR=bot
  mkdir -p "$FAKE_GH_STATE/pulls"
  BODY="$BATS_TEST_TMPDIR/body.md"
  printf 'Mô tả "có nháy" và \\ gạch.\n' > "$BODY"
}

ensure() { run bash "$AI/pr.sh" ensure build 42 ai/build-42-9001-1 "$P" "$B" "${1:-Tiêu đề}" "$BODY"; }

# seed <số> <nhánh> <body> [tác giả] [repo]
seed() {
  jq -nc --argjson n "$1" --arg ref "$2" --arg b "$3" --arg u "${4:-bot}" --arg r "${5:-o/r}" \
    '{number:$n, state:"open", title:"t", body:$b, user:{login:$u}, head:{ref:$ref, repo:{full_name:$r}}}' \
    > "$FAKE_GH_STATE/pulls/$1.json"
}

posts() { grep -c '^POST repos/o/r/pulls' "$FAKE_GH_STATE/calls" || true; }
body_of() { jq -r .body "$FAKE_GH_STATE/pulls/$1.json"; }

@test "chưa có PR thì tạo vào nhánh mặc định, dòng ẩn ở cuối" {
  ensure '@title "x" true'
  [ "$status" -eq 0 ]
  [ "$output" = 501 ]
  [ "$(jq -r .base.ref "$FAKE_GH_STATE/pulls/501.json")" = main ]
  [ "$(jq -r .title "$FAKE_GH_STATE/pulls/501.json")" = '@title "x" true' ]
  [ "$(jq -r .head.ref "$FAKE_GH_STATE/pulls/501.json")" = ai/build-42-9001-1 ]
  [ "$(body_of 501 | tail -n 1)" = "$MARK" ]
  body_of 501 | grep -qF 'Mô tả "có nháy" và \ gạch.'
}

@test "gọi hai lần chỉ tạo một PR" {
  ensure
  ensure
  [ "$status" -eq 0 ]
  [ "$output" = 501 ]
  [ "$(posts)" -eq 1 ]
}

@test "PR trùng từ run trước (thân CRLF) được dùng lại" {
  seed 7 ai/build-42-8000-1 "$(printf 'x\r\n\r\n%s\r\n' "$MARK")"
  ensure
  [ "$status" -eq 0 ]
  [ "$output" = 7 ]
  [ "$(posts)" -eq 0 ]
}

@test "PR mở khác nội dung thì thoát 6, không tạo" {
  seed 7 ai/build-42-8000-1 "<!-- ai-patch:$(printf 'c%.0s' $(seq 64)) base:$B -->"
  ensure
  [ "$status" -eq 6 ]
  [ "$(posts)" -eq 0 ]
}

@test "khác base cũng là khác nội dung" {
  seed 7 ai/build-42-8000-1 "<!-- ai-patch:$P base:$(printf 'd%.0s' $(seq 40)) -->"
  ensure
  [ "$status" -eq 6 ]
}

@test "dòng ẩn không ở cuối thì không được tin" {
  seed 7 ai/build-42-8000-1 "$(printf '%s\nchữ thêm sau' "$MARK")"
  ensure
  [ "$status" -eq 6 ]
  [ "$(posts)" -eq 0 ]
}

@test "PR do người khác tạo, dù mang đúng dòng ẩn, thì thoát 6" {
  seed 7 ai/build-42-8000-1 "$MARK" nguoi-khac
  ensure
  [ "$status" -eq 6 ]
  [ "$(posts)" -eq 0 ]
}

@test "hai PR mở khớp tiền tố thì thoát 6 dù một cái trùng" {
  seed 7 ai/build-42-8000-1 "$MARK"
  seed 8 ai/build-42-8001-1 "$MARK"
  ensure
  [ "$status" -eq 6 ]
  [ "$(posts)" -eq 0 ]
}

@test "issue 4, mode plan, và nhánh từ fork đều bị bỏ qua" {
  seed 7 ai/build-4-8000-1 khac
  seed 8 ai/plan-42-8000-1 khac
  seed 9 ai/build-42-8000-1 "$MARK" bot fork/r
  seed 10 ai/build-421-8000-1 khac
  ensure
  [ "$status" -eq 0 ]
  [ "$output" = 501 ]
}

@test "PR cần tìm nằm ở trang 2" {
  for i in $(seq 1 100); do seed "$i" "feat/x-$i" khac; done
  seed 101 ai/build-42-8000-1 "$MARK"
  ensure
  [ "$status" -eq 0 ]
  [ "$output" = 101 ]
  [ "$(posts)" -eq 0 ]
}

@test "dòng ai-patch giả trong body-file bị loại" {
  fake="<!-- ai-patch:$(printf 'e%.0s' $(seq 64)) base:$B -->"
  printf 'trước\n%s\nsau\n%s \r\n%s' "$fake" "$fake" "$fake" > "$BODY"
  ensure
  [ "$status" -eq 0 ]
  [ "$(body_of 501 | grep -c 'ai-patch:')" -eq 1 ]
  [ "$(body_of 501 | tail -n 1)" = "$MARK" ]
  body_of 501 | grep -qx sau
}

# shellcheck disable=SC2016  # dấu ` là chữ thật
@test "dòng chỉ nhắc tới ai-patch được giữ, dòng cuối vẫn là marker thật" {
  printf '| AC1 | `x ai-patch: y` |\n| AC2 | `%s` |\n' "$MARK" > "$BODY"
  ensure
  [ "$status" -eq 0 ]
  body_of 501 | grep -qF 'x ai-patch: y'
  body_of 501 | grep -qF '| AC2 |'
  [ "$(body_of 501 | tail -n 1)" = "$MARK" ]
}

@test "API liệt kê lỗi thì thoát 1 và không tạo" {
  FAKE_GH_FAIL="GET repos/o/r/pulls?state=open&per_page=100=500" ensure
  [ "$status" -eq 1 ]
  [ "$(posts)" -eq 0 ]
}

@test "API tạo lỗi thì thoát 1" {
  FAKE_GH_FAIL="POST repos/o/r/pulls=422" ensure
  [ "$status" -eq 1 ]
}

@test "sai tham số thì thoát 2, không gọi API" {
  local args
  for args in \
    "ensure fix 42 ai/build-42-1-1 $P $B t $BODY" \
    "ensure build 4x ai/build-42-1-1 $P $B t $BODY" \
    "ensure build 42 ai/build-4-1-1 $P $B t $BODY" \
    "ensure build 42 ai/build-42-1-1 abc $B t $BODY" \
    "ensure build 42 ai/build-42-1-1 $P ${B}0 t $BODY" \
    "ensure build 42 ai/build-42-1-1 $P $B t /khong/co" \
    "ensure build 42 ai/build-42-1-1 $P $B t" \
    "find"; do
    # shellcheck disable=SC2086
    run bash "$AI/pr.sh" $args
    [ "$status" -eq 2 ] || return 1
  done
  [ ! -e "$FAKE_GH_STATE/calls" ]
}

@test "thiếu PR_AUTHOR thì thoát 2" {
  unset PR_AUTHOR
  ensure
  [ "$status" -eq 2 ]
}

@test "find: không có thì không in gì, có thì in số, khác nội dung thì 6; không bao giờ tạo" {
  run bash "$AI/pr.sh" find build 42 "$P" "$B"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  seed 7 ai/build-42-8000-1 "$MARK"
  run bash "$AI/pr.sh" find build 42 "$P" "$B"
  [ "$status" -eq 0 ]
  [ "$output" = 7 ]
  seed 7 ai/build-42-8000-1 khac
  run bash "$AI/pr.sh" find build 42 "$P" "$B"
  [ "$status" -eq 6 ]
  [ "$(posts)" -eq 0 ]
}

# lost <0|1>: POST tạo PR trả 502; 1 là server đã tạo xong rồi mới mất phản hồi.
lost() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<SH
#!/usr/bin/env bash
if [[ "\$*" == *"POST repos/o/r/pulls"* ]]; then
  [[ $1 == 0 ]] || "$BATS_TEST_DIRNAME/fixtures/gh" "\$@" > /dev/null
  touch "$BATS_TEST_TMPDIR/posted"
  echo "gh: Bad Gateway (HTTP 502)" >&2
  exit 1
fi
[[ ! -f "$BATS_TEST_TMPDIR/posted" || -z "\${FAIL_AFTER:-}" ]] || export FAKE_GH_FAIL="GET repos/o/r/pulls?state=open&per_page=100=500"
exec "$BATS_TEST_DIRNAME/fixtures/gh" "\$@"
SH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}
# ensure mà chỉ giữ stdout: nơi gọi đọc số PR từ đó.
number() { run bash -c 'bash "$@" 2>/dev/null' _ "$AI/pr.sh" ensure build 42 ai/build-42-9001-1 "$P" "$B" T "$BODY"; }

@test "tạo xong nhưng phản hồi 502: tìm lại và trả số PR" {
  lost 1
  number
  [ "$status" -eq 0 ]
  [ "$output" = 501 ]
  [ "$(posts)" -eq 1 ]
}

@test "502 mà chưa tạo, hoặc không tìm lại được: thoát 1, không in gì, không tạo lại" {
  lost 0
  number
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  rm -f "$BATS_TEST_TMPDIR/posted"
  lost 1
  FAIL_AFTER=1 number
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "$(posts)" -eq 1 ]
}

@test "502 rồi tìm lại thấy PR khác nội dung: thoát 1" {
  lost 0
  sed -i.bak "s|touch|echo '{\"number\":9,\"state\":\"open\",\"body\":\"khac\",\"user\":{\"login\":\"bot\"},\"head\":{\"ref\":\"ai/build-42-8000-1\",\"repo\":{\"full_name\":\"o/r\"}}}' > '$FAKE_GH_STATE/pulls/9.json'; touch|" "$BATS_TEST_TMPDIR/bin/gh"
  number
  [ "$status" -eq 1 ]
  [ -z "$output" ]
}
