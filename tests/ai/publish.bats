#!/usr/bin/env bats
# publish.sh với remote là repo git tạm và gh giả. Remote không biết gì về API giả,
# nên "SHA hiện tại của main" do FAKE_GH_STATE/refs/heads_main quyết định.

# shellcheck disable=SC2016,SC2030,SC2031  # dấu ` và $1 trong nháy đơn là chữ thật; mỗi test một tiến trình

load helper

setup() {
  setup_fake_github
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

  # Bản chép scripts/ai để từng test thay được check_patch.sh; mặc định dùng bản thật.
  SCRIPTS="$BATS_TEST_TMPDIR/ai"
  cp -R "$AI" "$SCRIPTS"
  cp -R "$AI/../ci" "$BATS_TEST_TMPDIR/ci"

  REMOTE="$BATS_TEST_TMPDIR/srv/o/r.git"
  git init -q --bare "$REMOTE"
  git -C "$REMOTE" symbolic-ref HEAD refs/heads/main
  local seed="$BATS_TEST_TMPDIR/seed"
  git init -q "$seed"
  git -C "$seed" symbolic-ref HEAD refs/heads/main
  echo one >"$seed/README.md"
  git -C "$seed" add -A && git -C "$seed" commit -qm one
  echo '* filter=evil' >"$seed/.gitattributes"
  git -C "$seed" add -A && git -C "$seed" commit -qm two
  git -C "$seed" push -q "$REMOTE" main
  BASE="$(git -C "$seed" rev-parse HEAD)"
  echo "$BASE" >"$FAKE_GH_STATE/refs/heads_main"

  # Như actions/checkout: clone nông.
  PRODUCT="$BATS_TEST_TMPDIR/product"
  git clone -q --depth 1 "file://$REMOTE" "$PRODUCT"

  OUT="$BATS_TEST_TMPDIR/out"
  mkdir -p "$OUT"
  make_patch "$seed" "Trả về 200"
  echo '{"schema":1,"round":2}' >"$OUT/meta.json"

  export AI_ENABLED=true PR_AUTHOR=bot BASE_SHA="$BASE"
  export GITHUB_SERVER_URL="file://$BATS_TEST_TMPDIR/srv" GITHUB_RUN_ID=777 GITHUB_RUN_ATTEMPT=1
}

# make_patch <repo> <text AC1>
make_patch() {
  mkdir -p "$1/spec" "$1/tests/acceptance/42"
  printf -- '---\nid: 42\nstatus: approved\nsize: S\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: %s\n' "$2" >"$1/spec/42.md"
  echo 'test stub' >"$1/tests/acceptance/42/a.test.ts"
  git -C "$1" add -A
  git -C "$1" diff --cached --binary HEAD >"$OUT/patch.diff"
  git -C "$1" reset -q --hard HEAD
  PATCH_SHA="$(shasum -a 256 "$OUT/patch.diff" | cut -d' ' -f1)"
  export PATCH_SHA256="$PATCH_SHA"
}

stub_check() {
  printf '#!/usr/bin/env bash\necho "stub check_patch $1 $2 $3" >&2\nexit %s\n' "$1" >"$SCRIPTS/check_patch.sh"
}

# stdin rỗng: nếu lệnh trong repo sản phẩm bị gọi thì test đỏ chứ không treo.
publish() { run bash "$SCRIPTS/publish.sh" plan 42 S "$OUT" "$PRODUCT" </dev/null; }
branches() { git -C "$REMOTE" for-each-ref --format='%(refname:short)' refs/heads/ai; }
no_push() { [[ -z "$(branches)" ]] && ! grep -q '^POST repos/o/r/pulls' "$FAKE_GH_STATE/calls" 2>/dev/null; }
posts() { grep -c '^POST repos/o/r/pulls' "$FAKE_GH_STATE/calls"; }

@test "đạt: một nhánh, commit đúng hai file trên base, PR có issue, AC, vòng, link run" {
  publish
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "${lines[${#lines[@]}-1]}" = 501 ]
  [ "$(branches)" = "ai/plan-42-777-1" ]
  local c=ai/plan-42-777-1
  [ "$(git -C "$REMOTE" rev-parse "$c^")" = "$BASE" ]
  [ "$(git -C "$REMOTE" diff --name-only "$BASE" "$c" | tr '\n' ' ')" = "spec/42.md tests/acceptance/42/a.test.ts " ]
  [ "$(git -C "$REMOTE" log -1 --format='%an|%cn' "$c")" = "bot|bot" ]
  local body
  body="$(jq -r .body "$FAKE_GH_STATE/pulls/501.json")"
  [[ "$body" == *"#42"* ]] || return 1
  [[ "$body" == *'| AC1 | `Trả về 200` |'* ]] || return 1
  [[ "$body" == *"Số vòng: 2"* ]] || return 1
  [[ "$body" == *"Test do AI viết: đọc các file test trong tests/acceptance/42/ trước khi merge."* ]] || return 1
  [[ "$body" == *"/o/r/actions/runs/777"* ]] || return 1
  [[ "$body" == *"<!-- ai-patch:$PATCH_SHA base:$BASE -->" ]] || return 1
}

@test "AI_ENABLED khác true: thoát 9, không gọi API, không đẩy" {
  local v
  for v in false TRUE ""; do
    AI_ENABLED="$v" publish
    [ "$status" -eq 9 ] || return 1
  done
  unset AI_ENABLED
  publish
  [ "$status" -eq 9 ]
  [ ! -e "$FAKE_GH_STATE/calls" ]
  no_push
}

@test "patch bị đổi sau job agent: thoát 1, không đẩy" {
  echo >>"$OUT/patch.diff"
  publish
  [ "$status" -eq 1 ]
  [[ "$output" == *sha256* ]] || return 1
  no_push
}

@test "main trên remote đã đổi, checkout vẫn ở base: thoát 8, không đẩy" {
  echo 1111111111111111111111111111111111111111 >"$FAKE_GH_STATE/refs/heads_main"
  [ "$(git -C "$PRODUCT" rev-parse HEAD)" = "$BASE" ]
  publish
  [ "$status" -eq 8 ]
  no_push
}

@test "không đọc được main trên remote: thoát 1, không đẩy" {
  FAKE_GH_FAIL="GET repos/o/r/git/ref/heads/main=500" publish
  [ "$status" -eq 1 ]
  no_push
}

@test "checkout không ở base_sha: thoát 1, không đẩy" {
  git -C "$PRODUCT" commit -q --allow-empty -m khac
  publish
  [ "$status" -eq 1 ]
  no_push
}

@test "check_patch từ chối: thoát 7, không đẩy" {
  stub_check 7
  publish
  [ "$status" -eq 7 ]
  no_push
}

@test "patch không áp được: thoát khác 0, không đẩy" {
  stub_check 0
  echo 'khong phai patch' >"$OUT/patch.diff"
  PATCH_SHA256="$(shasum -a 256 "$OUT/patch.diff" | cut -d' ' -f1)"
  publish
  [ "$status" -eq 1 ]
  no_push
}

@test "hook, filter, fsmonitor, ký commit trong repo sản phẩm không chạy lệnh nào" {
  local evil="$BATS_TEST_TMPDIR/evil" hooks="$BATS_TEST_TMPDIR/hooks" h
  printf '#!/bin/sh\ntouch "%s/ran"\ncat\n' "$BATS_TEST_TMPDIR" >"$evil"
  mkdir -p "$hooks"
  for h in pre-commit commit-msg post-commit post-checkout pre-push reference-transaction post-index-change; do
    cp "$evil" "$hooks/$h"
    cp "$evil" "$PRODUCT/.git/hooks/$h"
  done
  chmod +x "$evil" "$hooks"/* "$PRODUCT"/.git/hooks/*
  git -C "$PRODUCT" config core.hooksPath "$hooks"
  git -C "$PRODUCT" config core.fsmonitor "$evil"
  git -C "$PRODUCT" config filter.evil.clean "$evil"
  git -C "$PRODUCT" config filter.evil.smudge "$evil"
  git -C "$PRODUCT" config commit.gpgsign true
  git -C "$PRODUCT" config gpg.program "$evil"
  rm -f "$BATS_TEST_TMPDIR/ran"
  publish
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ ! -e "$BATS_TEST_TMPDIR/ran" ]
  [ "$(git -C "$REMOTE" diff --name-only "$BASE" ai/plan-42-777-1 | wc -l | tr -d ' ')" = 2 ]
}

@test "chạy lại khi đã có PR: cùng số, không đẩy nhánh thứ hai" {
  publish
  [ "$status" -eq 0 ]
  GITHUB_RUN_ATTEMPT=2 publish
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = 501 ]
  [ "$(branches)" = "ai/plan-42-777-1" ]
  [ "$(posts)" -eq 1 ]
}

@test "đã có PR trùng mà nhánh của nó không còn commit này: dùng PR đó, không đẩy" {
  mkdir -p "$FAKE_GH_STATE/pulls"
  jq -nc --arg b "<!-- ai-patch:$PATCH_SHA base:$BASE -->" '{number:9, state:"open", body:$b,
    user:{login:"bot"}, head:{ref:"ai/plan-42-1-1", repo:{full_name:"o/r"}}}' >"$FAKE_GH_STATE/pulls/9.json"
  publish
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "${lines[${#lines[@]}-1]}" = 9 ]
  no_push
}

@test "PR mở khác nội dung: thoát 6, chưa đẩy gì" {
  mkdir -p "$FAKE_GH_STATE/pulls"
  jq -nc '{number:9, state:"open", body:"khac", user:{login:"bot"},
    head:{ref:"ai/plan-42-1-1", repo:{full_name:"o/r"}}}' >"$FAKE_GH_STATE/pulls/9.json"
  publish
  [ "$status" -eq 6 ]
  no_push
}

@test "đẩy nhánh xong mà tạo PR lỗi: chạy lại dùng tiếp nhánh đó" {
  FAKE_GH_FAIL_ONCE="POST repos/o/r/pulls=500" publish
  [ "$status" -eq 1 ]
  [ "$(branches)" = "ai/plan-42-777-1" ]
  sleep 1
  GITHUB_RUN_ATTEMPT=2 publish
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(branches)" = "ai/plan-42-777-1" ]
  [ "$(jq -r .head.ref "$FAKE_GH_STATE/pulls/501.json")" = "ai/plan-42-777-1" ]
}

@test "nhánh trùng tên khác nội dung: không ghi đè" {
  git -C "$BATS_TEST_TMPDIR/seed" commit -q --allow-empty -m khac
  git -C "$BATS_TEST_TMPDIR/seed" push -q "$REMOTE" HEAD:refs/heads/ai/plan-42-777-1
  local before
  before="$(git -C "$REMOTE" rev-parse ai/plan-42-777-1)"
  publish
  [ "$status" -eq 1 ]
  [ "$(git -C "$REMOTE" rev-parse ai/plan-42-777-1)" = "$before" ]
  [ "$(grep -c '^POST repos/o/r/pulls' "$FAKE_GH_STATE/calls" || true)" = 0 ]
}

@test "nội dung SPEC là dữ liệu: không mention, không đóng issue, không giả marker" {
  make_patch "$BATS_TEST_TMPDIR/seed" 'x` @org/team closes #1 <!-- | y'
  publish
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  local body
  body="$(jq -r .body "$FAKE_GH_STATE/pulls/501.json")"
  [[ "$body" == *'| AC1 | `` x` @org/team closes #1 <!-- \| y `` |'* ]] || { echo "$body"; return 1; }
  [[ "$(jq -r .title "$FAKE_GH_STATE/pulls/501.json")" != *org* ]] || return 1
}

@test "AC dài bị cắt vẫn là UTF-8 hợp lệ" {
  local pad
  for pad in "" a ab; do
    make_patch "$BATS_TEST_TMPDIR/seed" "$pad$(printf 'ế%.0s' $(seq 400))"
    rm -f "$FAKE_GH_STATE"/pulls/*.json
    GITHUB_RUN_ATTEMPT="$(( ${#pad} + 1 ))" publish
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [ "$(cat "$FAKE_GH_STATE"/pulls/*.json | jq -r .body | grep -c $'\xef\xbf\xbd')" = 0 ] || return 1
  done
}

@test "token không nằm trong tham số git, URL hay log, kể cả khi push lỗi" {
  export GH_TOKEN=ghs_SIEUBIMAT
  local real shim="$BATS_TEST_TMPDIR/shim" b64
  real="$(command -v git)"
  mkdir -p "$shim"
  printf '#!/bin/sh\necho "$*" >>"%s/argv"\nexec "%s" "$@"\n' "$BATS_TEST_TMPDIR" "$real" >"$shim/git"
  printf '#!/bin/sh\necho "::error::tu choi" >&2\nexit 1\n' >"$REMOTE/hooks/pre-receive"
  chmod +x "$shim/git" "$REMOTE/hooks/pre-receive"
  PATH="$shim:$PATH" publish
  [ "$status" -eq 1 ]
  b64="$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"
  grep -q push "$BATS_TEST_TMPDIR/argv"
  local secret
  for secret in "$GH_TOKEN" "$b64"; do
    [[ "$output" != *"$secret"* ]] || return 1
    [ "$(grep -c -- "$secret" "$BATS_TEST_TMPDIR/argv")" = 0 ] || return 1
  done
  [[ "$output" != *"::error::"* ]] || return 1
  no_push
}

@test "sai tham số hoặc thiếu env: thoát 2, không gọi API" {
  local args
  for args in "" "fix 42 S $OUT $PRODUCT" "plan 0 S $OUT $PRODUCT" "plan 42 L $OUT $PRODUCT" \
    "plan 42 S /khong/co $PRODUCT" "plan 42 S $OUT /khong/co"; do
    # shellcheck disable=SC2086
    run bash "$SCRIPTS/publish.sh" $args
    [ "$status" -eq 2 ] || return 1
  done
  local v
  for v in PATCH_SHA256 BASE_SHA PR_AUTHOR GH_TOKEN GITHUB_RUN_ID; do
    run env -u "$v" bash "$SCRIPTS/publish.sh" plan 42 S "$OUT" "$PRODUCT"
    [ "$status" -eq 2 ] || { echo "$v: $status $output"; return 1; }
  done
  [ ! -e "$FAKE_GH_STATE/calls" ]
}

# --- chế độ build ---

SPEC_OK='---\nid: 42\nstatus: approved   # chú thích approved\nsize: S\n---\n\nstatus: approved\n\n## Acceptance criteria\n\n- [ ] **AC1**: Trả về 200\n- [ ] **AC2**: Ghi log\n'

# build_base <SPEC theo cú pháp printf, "-" là không có file>: base mới có SPEC, test, code; patch sửa code.
build_base() {
  SEED="$BATS_TEST_TMPDIR/seed"
  mkdir -p "$SEED/spec" "$SEED/src" "$SEED/tests/acceptance/42"
  # shellcheck disable=SC2059
  [ "$1" = - ] || printf -- "$1" >"$SEED/spec/42.md"
  printf -- '---\nid: 9\nstatus: approved\nsize: S\n---\n' >"$SEED/spec/9.md"
  echo 'test stub' >"$SEED/tests/acceptance/42/a.test.ts"
  echo 'a' >"$SEED/src/a.ts"
  echo 'old' >"$SEED/src/old.ts"
  echo '*.md -diff' >>"$SEED/.gitattributes"
  if [ -n "${2:-}" ]; then chmod "$2" "$SEED/spec/42.md"; fi
  build_commit
  echo 'b' >"$SEED/src/a.ts"
  echo 'mới' >"$SEED/src/có dấu.ts"
  git -C "$SEED" mv src/old.ts src/new.ts
  build_patch
}
build_commit() {
  git -C "$SEED" add -A && git -C "$SEED" commit -qm base
  git -C "$SEED" push -q "$REMOTE" main
  BASE="$(git -C "$SEED" rev-parse HEAD)"
  export BASE_SHA="$BASE"
  echo "$BASE" >"$FAKE_GH_STATE/refs/heads_main"
  rm -rf "$PRODUCT"
  git clone -q --depth 1 "file://$REMOTE" "$PRODUCT"
}
build_patch() {
  git -C "$SEED" add -A
  git -C "$SEED" diff --cached --binary HEAD >"$OUT/patch.diff"
  git -C "$SEED" reset -q --hard HEAD
  set_sha
}
set_sha() {
  PATCH_SHA="$(shasum -a 256 "$OUT/patch.diff" | cut -d' ' -f1)"
  export PATCH_SHA256="$PATCH_SHA"
}
build() { run bash "$SCRIPTS/publish.sh" build 42 S "$OUT" "$PRODUCT" </dev/null; }
B1=ai/build-42-777-1

@test "build đạt: SPEC đích đổi đúng một dòng sang done, file khác đúng như patch" {
  build_base "$SPEC_OK"
  build
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "${lines[${#lines[@]}-1]}" = 501 ]
  [ "$(branches)" = "$B1" ]
  git -C "$REMOTE" show "$BASE:spec/42.md" | sed '3s/ approved / done /' >"$BATS_TEST_TMPDIR/want"
  git -C "$REMOTE" show "$B1:spec/42.md" | cmp - "$BATS_TEST_TMPDIR/want"
  grep -qx 'status: done   # chú thích approved' "$BATS_TEST_TMPDIR/want"
  [ "$(git -C "$REMOTE" -c core.quotePath=false diff --no-renames --name-only "$BASE" "$B1" | tr '\n' ,)" = \
    "spec/42.md,src/a.ts,src/có dấu.ts,src/new.ts,src/old.ts," ]
  local body
  body="$(jq -r .body "$FAKE_GH_STATE/pulls/501.json")"
  [[ "$body" == *"Issue: #42"* && "$body" == *"/o/r/blob/$(git -C "$REMOTE" rev-parse "$B1")/spec/42.md"* ]] || return 1
  [[ "$body" != *"Test do AI viết"* ]] || return 1
  [[ "$body" == *'| AC1 | `Trả về 200` |'* && "$body" == *'| AC2 | `Ghi log` |'* ]] || return 1
  [[ "$body" == *"Các AC đạt trong job verify, CI của PR này chạy lại:"* ]] || return 1
  [[ "$body" == *"Số vòng: 2"* && "$body" == *"/o/r/actions/runs/777"* ]] || return 1
  [ "$(grep -ciE 'close|fix|resolve' <<<"$body")" = 0 ]
}

@test "build: giữ mode của SPEC và việc thiếu xuống dòng cuối file" {
  build_base '---\nid: 42\nstatus: approved\nsize: S\n---\ncuối' 755
  build
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(git -C "$REMOTE" ls-tree "$B1" spec/42.md | cut -d' ' -f1)" = 100755 ]
  printf -- '---\nid: 42\nstatus: done\nsize: S\n---\ncuối' >"$BATS_TEST_TMPDIR/want"
  git -C "$REMOTE" show "$B1:spec/42.md" | cmp - "$BATS_TEST_TMPDIR/want"
}

# Cùng bảng dạng với verify.sh: nhận khi có đúng "status: approved", theo sau là hết dòng hoặc dấu cách.
@test "build: các dạng dòng status được nhận" {
  local s n=0
  for s in 'status: approved' 'status: approved ' 'status: approved # approved' 'status: approved x'; do
    n=$((n + 1))
    build_base "---\nid: 42\n$s\nsize: S\n---\nn$n\n"
    GITHUB_RUN_ATTEMPT=$n build
    [ "$status" -eq 0 ] || { echo "$s: $output"; return 1; }
    [ "$(git -C "$REMOTE" show "ai/build-42-777-$n:spec/42.md" | sed -n 3p)" = "${s/approved/done}" ] || { echo "$s"; return 1; }
    rm "$FAKE_GH_STATE"/pulls/*.json
  done
}

@test "build: SPEC ở base không phải approved: thoát 13, không đẩy" {
  local s
  for s in \
    '---\nid: 42\nstatus: done\n---\nstatus: approved\n' \
    '---\nid: 42\nstatus:  approved\n---\n' \
    '---\nid: 42\nstatus:approved\n---\n' \
    '---\nid: 42\n status: approved\n---\n' \
    '---\nid: 42\nstatus: "approved"\n---\n' \
    '---\nid: 42\nstatus: Approved\n---\n' \
    '---\nid: 42\nstatus: approved-x\n---\n' \
    '---\nid: 42\nstatus: approved\t# x\n---\n' \
    '---\r\nid: 42\r\nstatus: approved\r\n---\r\n' \
    '# x\n---\nstatus: approved\n---\n' \
    '-'; do
    rm -f "$BATS_TEST_TMPDIR/seed/spec/42.md"
    build_base "$s"
    build
    [ "$status" -eq 13 ] || { echo "$s: $status $output"; return 1; }
    [[ "$output" == *spec_invalid* ]] || return 1
    no_push || return 1
  done
}

@test "build: phép đổi status giống hệt verify.sh" {
  [ -f "$AI/verify.sh" ] || skip "verify.sh chưa có trên nhánh này"
  local f
  for f in verify publish; do
    sed -n '/NR == 1 && \$0 != "---"/,/END { if (!done) exit 1 }/s/^ *//p' "$AI/$f.sh" >"$BATS_TEST_TMPDIR/$f.awk"
    [ -s "$BATS_TEST_TMPDIR/$f.awk" ] || return 1
  done
  diff "$BATS_TEST_TMPDIR/verify.awk" "$BATS_TEST_TMPDIR/publish.awk"
}

@test "build: patch chạm SPEC hay test bị check_patch chặn, thoát 7, không đẩy" {
  local f
  for f in spec/42.md spec/9.md tests/acceptance/42/a.test.ts; do
    build_base "$SPEC_OK"
    echo them >>"$SEED/$f"
    build_patch
    build
    [ "$status" -eq 7 ] || { echo "$f: $status $output"; return 1; }
    no_push || return 1
  done
}

@test "build: dù check_patch bỏ sót, git diff --cached vẫn chặn SPEC và test bị sửa, không đẩy" {
  stub_check 0
  local f
  for f in spec/42.md tests/acceptance/42/a.test.ts; do
    build_base "$SPEC_OK"
    echo them >>"$SEED/$f"
    build_patch
    build
    [ "$status" -eq 1 ] || { echo "$f: $status $output"; return 1; }
    [[ "$output" == *"diff --cached"* ]] || return 1
    no_push || return 1
  done
}

@test "build: file trong patch mà không đổi gì sau khi áp thì dừng, không đẩy" {
  build_base "$SPEC_OK"
  printf -- '--- a/src/a.ts\n+++ b/src/a.ts\n@@ -1 +1 @@\n-a\n+b\n--- a/src/a.ts\n+++ b/src/a.ts\n@@ -1 +1 @@\n-b\n+a\n--- a/src/old.ts\n+++ b/src/old.ts\n@@ -1 +1 @@\n-old\n+x\n' >"$OUT/patch.diff"
  set_sha
  stub_check 0
  build
  [ "$status" -eq 1 ]
  [[ "$output" == *"diff --cached"* ]] || return 1
  no_push
}

@test "build: từng điều kiện dừng có sẵn vẫn đúng, không đẩy" {
  build_base "$SPEC_OK"
  AI_ENABLED=false build
  [ "$status" -eq 9 ]
  PATCH_SHA256="${BASE}${BASE:0:24}" build
  [ "$status" -eq 1 ]
  echo 1111111111111111111111111111111111111111 >"$FAKE_GH_STATE/refs/heads_main"
  build
  [ "$status" -eq 8 ]
  echo "$BASE" >"$FAKE_GH_STATE/refs/heads_main"
  mkdir -p "$FAKE_GH_STATE/pulls"
  jq -nc '{number:9, state:"open", body:"khac", user:{login:"bot"},
    head:{ref:"ai/build-42-1-1", repo:{full_name:"o/r"}}}' >"$FAKE_GH_STATE/pulls/9.json"
  build
  [ "$status" -eq 6 ]
  no_push
}

@test "build: chạy lại không tạo PR thứ hai; PR lỗi thì dùng tiếp nhánh cũ" {
  build_base "$SPEC_OK"
  FAKE_GH_FAIL_ONCE="POST repos/o/r/pulls=500" build
  [ "$status" -eq 1 ]
  [ "$(branches)" = "$B1" ]
  sleep 1
  GITHUB_RUN_ATTEMPT=2 build
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  GITHUB_RUN_ATTEMPT=3 build
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = 501 ]
  [ "$(branches)" = "$B1" ]
  [ "$(posts)" -eq 2 ]
}

# --- bảng AC trong PR ---

# publish_spec: đọc phần sau front-matter từ stdin, publish chế độ plan với SPEC đó.
publish_spec() {
  SEED="$BATS_TEST_TMPDIR/seed"
  mkdir -p "$SEED/spec" "$SEED/tests/acceptance/42"
  { printf -- '---\nid: 42\nstatus: approved\nsize: S\n---\n\n'; cat; } >"$SEED/spec/42.md"
  cp "$SEED/spec/42.md" "$BATS_TEST_TMPDIR/spec.md"
  echo t >"$SEED/tests/acceptance/42/a.test.ts"
  build_patch
  publish
}
pr_body() { jq -r .body "$FAKE_GH_STATE"/pulls/*.json; }
table_acs() { pr_body | sed -n 's/^| AC\([0-9][0-9]*\) | .*/\1/p' | tr '\n' ' '; }
report_acs() {
  python3 -I -B -c 'import runpy, sys
print("".join(n + " " for n in runpy.run_path(sys.argv[1])["read_spec"](sys.argv[2])[1]))' \
    "$AI/../ci/acceptance_report.py" "$BATS_TEST_TMPDIR/spec.md"
}

@test "bảng AC trùng danh sách của acceptance_report" {
  publish_spec <<'MD'
## Problem

- [ ] **AC1**: Dòng này không phải AC.

## Acceptance criteria

- [ ] **AC1**: Tắt kiểm quyền.
- [ ] **AC2** Xoá log
- [X] **AC3**: Chữ X hoa
- [x] **AC4**:ghi ai-patch: y
 - [ ] **AC5**: thụt đầu dòng
* [ ] **AC6**: dấu sao
- [ ] **AC07**: số 0 đứng đầu
### Mục con
- [ ] **AC8**

## Khác

- [ ] **AC9**: ngoài mục
MD
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(report_acs)" = "1 2 3 4 07 8 " ]
  [ "$(table_acs)" = "$(report_acs)" ] || { pr_body; return 1; }
  pr_body | grep -qxF '| AC1 | `Tắt kiểm quyền.` |'
  pr_body | grep -qxF '| AC2 | `Xoá log` |'
  pr_body | grep -qxF '| AC4 | `ghi ai-patch: y` |'
  pr_body | grep -qxF '| AC8 | (trống) |'
}

@test "AC dài ghi rõ đã cắt; AC vừa đủ thì không" {
  publish_spec <<<"## Acceptance criteria
- [ ] **AC1**: $(printf 'ế%.0s' $(seq 300))
- [ ] **AC2**: $(printf 'ế%.0s' $(seq 301))"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  pr_body | grep -qE '^\| AC1 \| `(ế)+` \|$'
  pr_body | grep -qE '^\| AC2 \| `(ế)+` \(đã cắt, đọc SPEC\) \|$'
}

@test "quá 50 AC thì ghi số AC bị bỏ phía trên bảng" {
  publish_spec <<<"## Acceptance criteria
$(for i in $(seq 53); do echo "- [ ] **AC$i**: x"; done)"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(pr_body | grep -c '^| AC[0-9]')" = 50 ]
  pr_body | sed '/^| AC | /q' | grep -qF 'bỏ 3 AC'
}

# outside: ghi chú về dòng ngoài bảng, chỉ lấy phần phía trên bảng.
outside() { pr_body | sed '/^| AC | /q' | grep 'không nằm trong bảng' || true; }

@test "AC nhiều dòng, câu dẫn, dòng sai chỗ: ghi số dòng phía trên bảng, không in nội dung" {
  publish_spec <<'MD'
## Acceptance criteria

Câu dẫn BIMAT0.

- [ ] **AC1**: Trả về 200
  và xoá BIMAT1

  Ngoại lệ: BIMAT2
### BIMAT3
- [ ] **AC2**: Ghi log

## Khác

Ngoài mục, không tính.
MD
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  # Số dòng của cả file: front-matter và dòng trống sau nó chiếm 6 dòng.
  [ "$(outside)" = "SPEC có 4 dòng trong mục Acceptance criteria không nằm trong bảng (dòng 9, 12, 14, 15): đọc SPEC trước khi duyệt." ] || { pr_body; return 1; }
  for n in 9:BIMAT0 12:BIMAT1 14:BIMAT2 15:BIMAT3; do
    sed -n "${n%%:*}p" "$BATS_TEST_TMPDIR/spec.md" | grep -qF "${n#*:}"
  done
  [ "$(pr_body | grep -c BIMAT)" = 0 ]
  [ "$(table_acs)" = "1 2 " ]
}

@test "SPEC chuẩn: không có ghi chú dòng ngoài bảng; dòng trống không tính" {
  printf '## Acceptance criteria\n\n \t \n- [ ] **AC1**: a\n\n- [ ] **AC2**: b\n   \n## Khác\nx\n' >"$BATS_TEST_TMPDIR/s"
  publish_spec <"$BATS_TEST_TMPDIR/s"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(table_acs)" = "1 2 " ]
  [ -z "$(outside)" ]
}

@test "nhiều dòng ngoài bảng: đếm đủ, chỉ liệt kê 20 số dòng đầu" {
  publish_spec <<<"## Acceptance criteria
- [ ] **AC1**: a
$(for i in $(seq 21); do echo "  dòng $i"; done)"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [[ "$(outside)" == "SPEC có 21 dòng "*"(dòng 9, 10, "*", 28, ...): đọc SPEC trước khi duyệt." ]] || { pr_body; return 1; }
  [ "$(outside | grep -oE '[0-9]+(,|\))' | wc -l | tr -d ' ')" = 20 ]
}

# cut_note: ghi chú về mục bị ngắt ở tiêu đề rỗng, chỉ lấy phần phía trên bảng.
cut_note() { pr_body | sed '/^| AC | /q' | grep 'tiêu đề rỗng' || true; }

@test "mục Acceptance criteria bị ngắt bởi tiêu đề không có chữ: ghi số dòng, không in nội dung" {
  for h in '## ' '## <!-- BIMAT -->' '## <!-- a --> <!-- b -->' '## ##' '## &nbsp;' '## <b></b>' $'## \xe2\x80\x8b'; do
    rm -f "$FAKE_GH_STATE"/pulls/*.json
    export GITHUB_RUN_ATTEMPT=$((${GITHUB_RUN_ATTEMPT:-1} + 1)) # nhánh mới cho mỗi lượt
    # Bản thật chặn U+200B bằng mã 7 (check_patch.bats kiểm); ở đây kiểm lớp sau.
    [[ "$h" != *$'\xe2\x80\x8b' ]] || stub_check 0
    printf '## Acceptance criteria\n- [ ] **AC1**: a\n%s\nBIMAT\n' "$h" >"$BATS_TEST_TMPDIR/s"
    publish_spec <"$BATS_TEST_TMPDIR/s"
    [ "$status" -eq 0 ] || { echo "[$h] $output"; return 1; }
    [ "$(cut_note)" = "Mục Acceptance criteria của SPEC bị ngắt ở tiêu đề rỗng hoặc quá dài (dòng 9), phần sau đó không nằm trong bảng: đọc SPEC trước khi duyệt." ] || { echo "[$h]"; pr_body; return 1; }
    [ "$(pr_body | grep -c BIMAT)" = 0 ]
  done
}

@test "tiêu đề có chữ, hoặc tiêu đề rỗng ở mục khác: không báo mục bị ngắt" {
  for rest in '## Khác\nx' '## <!-- x --> Khác' '## 2' '## Khác\n## \nx'; do
    rm -f "$FAKE_GH_STATE"/pulls/*.json
    export GITHUB_RUN_ATTEMPT=$((${GITHUB_RUN_ATTEMPT:-1} + 1)) # nhánh mới cho mỗi lượt
    printf "## \n## Acceptance criteria\n- [ ] **AC1**: a\n$rest\n" >"$BATS_TEST_TMPDIR/s"
    publish_spec <"$BATS_TEST_TMPDIR/s"
    [ "$status" -eq 0 ] || { echo "[$rest] $output"; return 1; }
    [ "$(table_acs)" = "1 " ]
    [ -z "$(cut_note)" ] || { echo "[$rest]"; pr_body; return 1; }
  done
}

@test "tiêu đề quá 1000 ký tự: báo mục bị ngắt mà không chạy regex; đúng 1000 thì không báo" {
  printf '## Acceptance criteria\n- [ ] **AC1**: a\n## %01000d\n' 0 >"$BATS_TEST_TMPDIR/s"
  publish_spec <"$BATS_TEST_TMPDIR/s"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(table_acs)" = "1 " ]
  [ -z "$(cut_note)" ]
  rm -f "$FAKE_GH_STATE"/pulls/*.json
  export GITHUB_RUN_ATTEMPT=2
  printf '## Acceptance criteria\n- [ ] **AC1**: a\n## %01001d\n' 0 >"$BATS_TEST_TMPDIR/s"
  publish_spec <"$BATS_TEST_TMPDIR/s"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [[ "$(cut_note)" == *"(dòng 9)"* ]]
}

@test "build: ghi chú dòng ngoài bảng cũng có" {
  build_base '---\nid: 42\nstatus: approved\nsize: S\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: a\n  tiếp\n'
  build
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [[ "$(outside)" == "SPEC có 1 dòng "*"(dòng 10)"* ]] || { pr_body; return 1; }
}

@test "backtick, backslash trước dấu |, ký tự điều khiển không thoát khỏi code span" {
  stub_check 0 # bản thật đã chặn U+202E bằng mã 7; ở đây kiểm lớp sau
  printf '## Acceptance criteria\n- [ ] **AC1**: gọi `f` và ``g``\n- [ ] **AC2**: a \\| @org/team\n- [ ] **AC3**: x\001\xe2\x80\xaey\n' >"$BATS_TEST_TMPDIR/s"
  publish_spec <"$BATS_TEST_TMPDIR/s"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  pr_body | grep -qxF '| AC1 | ``` gọi `f` và ``g`` ``` |'
  pr_body | grep -qxF '| AC2 | `a \ \| @org/team` (đã đổi ký tự, đọc SPEC) |'
  pr_body | grep -qxF '| AC3 | `x  y` (đã đổi ký tự, đọc SPEC) |'
}

@test "SPEC không phải UTF-8 lọt qua check_patch: thoát 13, không đẩy" {
  stub_check 0 # bản thật đã chặn bằng mã 7; ở đây kiểm lớp sau
  printf '## Acceptance criteria\n- [ ] **AC1**: \xff\n' >"$BATS_TEST_TMPDIR/s"
  publish_spec <"$BATS_TEST_TMPDIR/s"
  [ "$status" -eq 13 ]
  no_push
}

@test "bash -x không in token" {
  export GH_TOKEN=ghs_SIEUBIMAT
  run bash -x "$SCRIPTS/publish.sh" plan 42 S "$OUT" "$PRODUCT" </dev/null
  [ "$status" -eq 0 ]
  local secret
  for secret in "$GH_TOKEN" "$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"; do
    [ "$(grep -cF -- "$secret" <<<"$output")" = 0 ] || return 1
  done
}
