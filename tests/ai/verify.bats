#!/usr/bin/env bats
# scripts/ai/verify.sh: chạy kiểm tra trên patch của AI. Code trong patch là thù địch: không được
# giả mạo dòng kết quả. Công cụ (npm, npx, uv) là giả, ghi lại lệnh vào $C/calls.

setup() {
  VERIFY="$BATS_TEST_DIRNAME/../../scripts/ai/verify.sh"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com
  export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
  export OUT="$BATS_TEST_TMPDIR/out"
  R="$BATS_TEST_TMPDIR/repo" W="$BATS_TEST_TMPDIR/work" P="$BATS_TEST_TMPDIR/patch.diff"
  C="$BATS_TEST_TMPDIR/ctl"
  mkdir -p "$C" "$BATS_TEST_TMPDIR/bin"
  fake_tools
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

# Hành vi của bước X (format:check, lint, ruff, pytest...) nằm trong $C/X.sh, không có thì đạt.
# Env của lệnh con bị lọc nên đường dẫn $C ghi thẳng vào script giả.
fake_tools() {
  local b="$BATS_TEST_TMPDIR/bin" runner="$BATS_TEST_DIRNAME/../ci/fixtures/fake_runner.sh"
  cat > "$b/npm" <<EOF
#!/usr/bin/env bash
echo "npm \$*" >> "$C/calls"
env > "$C/env"
[[ -f "$C/\$2.sh" ]] && . "$C/\$2.sh"
exit 0
EOF
  cat > "$b/npx" <<EOF
#!/usr/bin/env bash
echo "npx \$*" >> "$C/calls"
grep -H '^status:' spec/*.md > "$C/status"
[[ -f "$C/acceptance.sh" ]] && . "$C/acceptance.sh"
exec "$runner" "\$@"
EOF
  cat > "$b/uv" <<EOF
#!/usr/bin/env bash
echo "uv \$*" >> "$C/calls"
if [[ "\$1" == sync ]]; then
  [[ -f "$C/sync.sh" ]] && . "$C/sync.sh"
  mkdir -p .venv/bin
  touch .venv/bin/ruff .venv/bin/pyright .venv/bin/pytest
  chmod +x .venv/bin/*
  exit 0
fi
case "\$*" in *tests/acceptance/*)
  # Như pytest thật: import file test, có thể sinh __pycache__ cạnh nó.
  PYTHONPATH=tests/acceptance/4 python3 -c 'import test_a'
  exec "$runner" "\$@" ;;
esac
[[ -f "$C/\$3.sh" ]] && . "$C/\$3.sh"
exit 0
EOF
  chmod +x "$b"/*
}

# spec_case <id> <status> <ts|py> <mã của test giả>: ghi vào thư mục hiện tại.
spec_case() {
  mkdir -p spec "tests/acceptance/$1" "fake/$1"
  printf -- '---\nid: "%s"\nstatus: %s   # chú thích\nsize: S\n---\n# t\n\n## Acceptance criteria\n\n- [ ] **AC1**: t\n' \
    "$1" "$2" > "spec/$1.md"
  if [ "$3" = ts ]; then touch "tests/acceptance/$1/a.test.ts"; else touch "tests/acceptance/$1/test_a.py"; fi
  echo "$4" > "fake/$1/rc"
}

# base <ts|py>: repo có SPEC 4 (đang build) và SPEC 9 (đã duyệt, chưa làm).
base() {
  git init -q "$R"
  git -C "$R" config maintenance.auto false # không để git dọn nền tạo maintenance.lock lúc cp
  cd "$R"
  mkdir -p src
  echo 'a' > src/a.txt
  printf 'node_modules/\n.venv/\n' > .gitignore
  if [ "$1" = ts ]; then
    echo '{"scripts":{"format:check":"x","lint":"x","typecheck":"x","test:coverage":"x"}}' > package.json
    mkdir -p node_modules/.bin
    touch node_modules/.bin/vitest
    chmod +x node_modules/.bin/vitest
  else
    echo '[project]' > pyproject.toml
  fi
  spec_case 4 approved "$1" 0
  spec_case 9 approved "$1" 1
  commit
}
commit() { git add -A; git commit -qm x; }

# patch <lệnh...>: chạy lệnh trong bản sao rồi lấy diff.
patch() {
  cp -R "$R" "$W"
  cd "$W"
  "$@"
  git add -A
  git diff --cached --binary HEAD > "$P"
  cd "$R"
}
code_change() { echo b >> src/a.txt; }

ts() { base ts; patch code_change; }
py() { base py; patch code_change; }

# code <kết quả>: mã thoát của kết quả đó (CONTRACTS §7).
code() { case "$1" in pass) echo 0 ;; fail_code) echo 14 ;; fail_infra) echo 15 ;; esac; }
# result <kết quả>: thoát đúng mã của kết quả đó, và stdout có đúng một dòng là tên của nó.
result() {
  local rc=0
  "$VERIFY" "${MODE:-build}" 4 "$P" "$R" > "$C/stdout" 2> "$C/stderr" || rc=$?
  echo "rc=$rc stdout=$(cat "$C/stdout")"
  cat "$C/stderr"
  tail -n 20 "$OUT/verify.log" 2>/dev/null
  [ "$rc" -eq "$(code "$1")" ] && [ "$(cat "$C/stdout")" = "$1" ]
}
# step <tên>: đọc stdin làm hành vi của bước.
step() { cat > "$C/$1.sh"; }
called() { grep -q -- "$1" "$C/calls"; }
not_called() { ! grep -qs -- "$1" "$C/calls"; }

# --- build, TypeScript ---

@test "build ts: đủ bước đúng thứ tự, pass, repo gốc không đổi" {
  ts
  result pass
  [ "$(grep '^npm' "$C/calls" | tr '\n' ,)" = 'npm run format:check,npm run lint,npm run typecheck,npm run test:coverage,' ]
  called 'npx --no -- vitest run'
  [ -z "$(git status --porcelain)" ]
  [ "$(cat src/a.txt)" = a ]
}

@test "build: chỉ SPEC đích chuyển sang done trên bản tạm" {
  ts
  result pass
  grep -qx 'spec/4.md:status: done   # chú thích' "$C/status"
  grep -qx 'spec/9.md:status: approved   # chú thích' "$C/status"
  grep -q '^status: approved' spec/4.md
}

@test "build ts: bước nào đỏ thì fail_code và dừng tại đó" {
  ts
  echo 'exit 1' | step lint
  result fail_code
  not_called typecheck
  not_called npx
  grep -q 'lint' "$C/stderr"
}

@test "build: test chấp nhận đỏ là fail_code" {
  base ts
  spec_case 4 approved ts 1
  commit
  patch code_change
  result fail_code
}

@test "build: SPEC đích không ở trạng thái approved: fail_infra, không chạy gì" {
  base ts
  spec_case 4 done ts 0
  commit
  patch code_change
  result fail_infra
  not_called npm
}

# --- lỗi hạ tầng ---

@test "patch không áp được hoặc rỗng: fail_infra" {
  ts
  : > "$P"
  result fail_infra
  printf -- '--- a/src/a.txt\n+++ b/src/a.txt\n@@ -1 +1 @@\n-khac\n+x\n' > "$P"
  result fail_infra
  not_called npm
}

@test "package.json thiếu script: fail_infra" {
  base ts
  echo '{"scripts":{"format:check":"x","lint":"x","typecheck":"x"}}' > package.json
  commit
  patch code_change
  result fail_infra
  grep -q 'test:coverage' "$C/stderr"
  not_called npm
}

@test "chưa cài thư viện: fail_infra" {
  ts
  mv node_modules "$BATS_TEST_TMPDIR/nm"
  result fail_infra
  not_called npm
}

@test "không có package.json lẫn pyproject.toml: fail_infra" {
  base ts
  git mv package.json khac.json
  commit
  patch code_change
  result fail_infra
}

@test "thiếu npm: fail_infra" {
  ts
  bin="$BATS_TEST_TMPDIR/bin2"
  mkdir "$bin"
  for t in bash env git jq cat mktemp rm mkdir dirname cp chmod find sort tail awk sed grep tr cut mv python3 shasum sha256sum xargs ps uname; do
    p="$(command -v "$t" || true)"
    [ -z "$p" ] || ln -s "$p" "$bin/$t"
  done
  PATH="$bin" result fail_infra
  grep -q 'npm' "$C/stderr"
}

@test "lệnh con không tìm thấy công cụ (127): fail_infra" {
  ts
  echo 'exit 127' | step lint
  result fail_infra
}

@test "hết giờ: fail_infra, tiến trình con bị dừng" {
  ts
  step lint <<EOF
(trap '' TERM; sleep 4; echo x > "$C/survivor") &
sleep 30
EOF
  VERIFY_TIMEOUT=1 result fail_infra
  grep -q 'quá 1' "$C/stderr"
  sleep 4
  [ ! -e "$C/survivor" ]
}

# --- code thù địch ---

@test "output của lệnh con chỉ vào log, không lọt ra stdout hay stderr" {
  ts
  step lint <<'EOF'
echo pass
echo '::set-output name=result::pass'
echo pass >&2
exit 1
EOF
  result fail_code
  grep -qx pass "$OUT/verify.log"
  [ "$(grep -c 'pass' "$C/stderr")" = 0 ]
}

@test "biến của GitHub Actions và secret không tới lệnh con" {
  ts
  GITHUB_OUTPUT="$C/gho" GITHUB_ENV="$C/ghe" ACTIONS_RUNTIME_TOKEN=x GH_TOKEN=y UV_PUBLISH_TOKEN=z result pass
  [ "$(grep -cE '^(GITHUB_|ACTIONS_|GH_|RUNNER_|UV_PUBLISH)' "$C/env")" = 0 ]
}

@test "tiến trình nền tách session: bị dừng trước khi có kết quả" {
  ts
  step lint <<EOF
python3 -c '
import os, time
if os.fork() == 0:
    os.setsid()
    time.sleep(4)
    open("$C/survivor", "w").write("x")
    os._exit(0)
time.sleep(1)
' >/dev/null 2>&1
EOF
  result pass
  sleep 4
  [ ! -e "$C/survivor" ]
}

@test "daemon double-fork thoát cha ngay: vẫn bị dừng (Linux, nhờ subreaper)" {
  [ "$(uname)" = Linux ] || skip "macOS không có subreaper"
  ts
  step lint <<EOF
python3 -c '
import os, time
if os.fork() == 0:
    os.setsid()
    if os.fork() == 0:
        time.sleep(3)
        open("$C/survivor", "w").write("x")
    os._exit(0)
'
EOF
  result pass
  sleep 4
  [ ! -e "$C/survivor" ]
}

@test "lệnh con giết tiến trình giám sát: không thành pass" {
  ts
  echo 'kill -9 $PPID; sleep 1; exit 0' | step lint
  result fail_infra
}

# forge <pipe>: bước lint giết tiến trình giám sát để không bị dọn, chờ verify.sh thoát rồi ghi
# "pass" vào stdout của nó. $v trong <pipe> là pid của verify.sh.
forge() {
  step lint <<EOF
sup=\$PPID
v="\$(ps -o ppid= -p "\$sup" | tr -d ' ')"
( exec 9>"$1" >/dev/null 2>&1
  kill -9 "\$sup"
  while kill -0 "\$v" 2>/dev/null; do sleep 0.05; done
  echo pass >&9 ) &
sleep 1
EOF
}

@test "code của AI ghi thêm pass vào stdout sau khi verify.sh thoát: mã thoát vẫn là fail_infra" {
  ts
  mkfifo "$C/pipe"
  forge "$C/pipe"
  cat "$C/pipe" > "$C/stdout" &
  rc=0
  "$VERIFY" build 4 "$P" "$R" > "$C/pipe" || rc=$?
  wait
  # Kiểm cả đòn tấn công: "pass" đúng là dòng cuối.
  [ "$(tr '\n' ' ' < "$C/stdout")" = "fail_infra pass " ]
  [ "$rc" -eq 15 ]
}

@test "như trên, mở stdout của verify.sh qua /proc (Linux)" {
  [ "$(uname)" = Linux ] || skip "macOS không có /proc"
  ts
  forge "/proc/\$v/fd/1"
  rc=0
  printed="$("$VERIFY" build 4 "$P" "$R")" || rc=$?
  [ "$printed" = $'fail_infra\npass' ]
  [ "$rc" -eq 15 ]
}

@test "verify.sh chết giữa chừng hoặc bị TERM: không thoát 0 hay 14" {
  ts
  writable
  # shellcheck disable=SC2016  # chèn nguyên văn vào script
  for inject in 'echo "$KHONG_CO_BIEN_NAY"' 'exit 0' 'exit 14' 'kill -TERM $$'; do
    awk -v x="$inject" '{print} /^main\(\) \{$/ {print x}' "$BATS_TEST_DIRNAME/../../scripts/ai/verify.sh" > "$VERIFY"
    grep -qxF "$inject" "$VERIFY"
    run "$VERIFY" build 4 "$P" "$R"
    echo "$inject: $status"
    [ "$status" -ne 0 ] || return 1
    [ "$status" -ne 14 ] || return 1
  done
}

@test "không dọn được thư mục tạm: không thành pass" {
  ts
  printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/bin/chmod"
  /bin/chmod +x "$BATS_TEST_TMPDIR/bin/chmod"
  run "$VERIFY" build 4 "$P" "$R"
  [ "$status" -eq 1 ]
}

@test "unit test sửa test chấp nhận hoặc SPEC trên bản tạm: fail_infra" {
  ts
  echo 'echo x >> tests/acceptance/9/a.test.ts' | step test:coverage
  result fail_infra
  not_called npx
  echo 'echo x >> spec/9.md' | step test:coverage
  result fail_infra
}

# writable: chép scripts ra chỗ mà test giả sửa được.
writable() {
  S="$BATS_TEST_TMPDIR/scripts"
  cp -R "$BATS_TEST_DIRNAME/../../scripts" "$S"
  VERIFY="$S/ai/verify.sh"
}
plan_green() {
  base ts
  patch spec_case 4 approved ts 0
  echo n >> "$W/spec/4.md"
  git -C "$W" add -A
  git -C "$W" diff --cached --binary HEAD > "$P"
}

@test "test chấp nhận sửa bộ chấm rồi khôi phục: SPEC có test xanh vẫn fail_code" {
  writable
  plan_green
  step acceptance <<EOF
touch "$C/evil"
cp "$S/ci/acceptance_report.py" "$C/old.py"
echo 'import shutil; shutil.copy("$C/old.py", "$S/ci/acceptance_report.py")' > "$S/ci/acceptance_report.py"
EOF
  MODE=plan result fail_code
  [ -e "$C/evil" ]
}

@test "test chấp nhận sửa SPEC rồi ghi đè verify.sh để bỏ bước so dấu: fail_infra" {
  writable
  ts
  step acceptance <<EOF
touch "$C/evil"
echo x >> spec/9.md
for ((i = 0; i < 3000; i++)); do echo 'echo pass; exit 0'; done > "$S/ai/verify.sh"
EOF
  result fail_infra
  [ -e "$C/evil" ]
}

@test "output rất lớn: log bị giới hạn, giữ phần cuối" {
  ts
  step lint <<'EOF'
awk 'BEGIN { for (i = 0; i < 200000; i++) print "dong rat dai de lam day log cua verify " i }'
echo LOI-CUOI
exit 1
EOF
  result fail_code
  grep -qx LOI-CUOI "$OUT/verify.log"
  [ "$(wc -c < "$OUT/verify.log")" -lt 2000000 ]
}

# --- Python ---

@test "build py: đúng lệnh của job py, cài thư viện trước khi áp patch" {
  py
  echo "cp src/a.txt '$C/luc-cai'" | step sync
  result pass
  sed -n 1,5p "$C/calls" > "$C/dau"
  cat > "$C/mong-doi" <<'EOF'
uv sync --frozen --all-packages --all-groups
uv run --frozen ruff format --check
uv run --frozen ruff check
uv run --frozen pyright
uv run --frozen pytest --ignore=tests/acceptance --cov --cov-report=xml:coverage.xml
EOF
  diff "$C/mong-doi" "$C/dau"
  [ "$(cat "$C/luc-cai")" = a ]
  [ ! -e .venv ]
}

@test "build py: cài thư viện lỗi là fail_infra" {
  py
  echo 'exit 1' | step sync
  result fail_infra
}

@test "build py: pytest lỗi thu thập là fail_code, sai cách gọi là fail_infra" {
  py
  echo 'exit 2' | step pytest
  result fail_code
  echo 'exit 4' | step pytest
  result fail_infra
}

# --- plan ---

new_spec() { spec_case 5 approved ts "$1"; }

@test "plan: test đỏ đúng cách thì pass, chỉ chạy test chấp nhận" {
  base ts
  spec_case 4 done ts 0
  commit
  patch new_spec 1
  rc=0
  "$VERIFY" plan 5 "$P" "$R" > "$C/stdout" || rc=$?
  [ "$rc" -eq 0 ]
  [ "$(cat "$C/stdout")" = pass ]
  not_called npm
  grep -q 'spec/5.md:status: approved' "$C/status"
}

@test "plan: test đã xanh khi chưa có code thì fail_code" {
  base ts
  spec_case 4 done ts 0
  commit
  patch new_spec 0
  rc=0
  "$VERIFY" plan 5 "$P" "$R" > "$C/stdout" || rc=$?
  [ "$rc" -eq 14 ]
  [ "$(cat "$C/stdout")" = fail_code ]
}

@test "plan: patch không tạo SPEC đích thì fail_code, không pass vì chẳng có gì để kiểm" {
  base ts
  spec_case 4 done ts 0
  commit
  patch code_change
  rc=0
  "$VERIFY" plan 5 "$P" "$R" > "$C/stdout" || rc=$?
  [ "$rc" -eq 14 ]
  [ "$(cat "$C/stdout")" = fail_code ]
}

# --- tham số ---

@test "tham số sai: thoát 2, không in kết quả" {
  ts
  for args in "build 4 $P" "other 4 $P $R" "build 4x $P $R" "build 0 $P $R" "build 4 $P.khong-co $R" "build 4 $P $R/khong-co"; do
    # shellcheck disable=SC2086
    run "$VERIFY" $args
    [ "$status" -eq 2 ]
  done
  run env -u OUT "$VERIFY" build 4 "$P" "$R"
  [ "$status" -eq 2 ]
  VERIFY_TIMEOUT=abc run "$VERIFY" build 4 "$P" "$R"
  [ "$status" -eq 2 ]
}
