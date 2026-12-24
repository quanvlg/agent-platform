#!/usr/bin/env bats
# scripts/ai/check_patch.sh: chốt chặn patch của model trước khi thành PR. Patch là dữ liệu thù địch.

setup() {
  CHECK="$BATS_TEST_DIRNAME/../../scripts/ai/check_patch.sh"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com
  export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
  R="$BATS_TEST_TMPDIR/repo"
  W="$BATS_TEST_TMPDIR/work"
  P="$BATS_TEST_TMPDIR/patch.diff"
  git init -q "$R"
  git -C "$R" config maintenance.auto false # không để git dọn nền tạo maintenance.lock lúc cp
  mkdir -p "$R/.github/workflows" "$R/spec" "$R/src" "$R/tests/acceptance"
  printf 'name: ci\non: push\njobs: {}\n' > "$R/.github/workflows/ci.yml"
  echo 'template' > "$R/spec/_TEMPLATE.md"
  echo 'export const a = 1;' > "$R/src/app.ts"
  : > "$R/tests/acceptance/.gitkeep"
  commit_base
}

commit_base() {
  git -C "$R" add -A
  git -C "$R" commit -qm base
}

# work: bản sao của repo để tạo patch, giữ repo cần kiểm luôn sạch.
# ignorecase=false để dựng được patch khác hoa thường cả trên macOS.
work() { W="$(mktemp -d "$BATS_TEST_TMPDIR/work.XXXXXX")/repo"; cp -R "$R" "$W"; git -C "$W" config core.ignorecase false; }

# mkpatch: patch giống CONTRACTS §4.
mkpatch() {
  git -C "$W" add -A
  git -C "$W" diff --cached --binary HEAD > "$P"
}

# spec_file <đường dẫn> [dòng front-matter...]
spec_file() {
  local f="$1"
  shift
  (( $# )) || set -- 'id: 4' 'status: approved' 'size: S'
  mkdir -p "$(dirname "$f")"
  { echo '---'; printf '%s\n' "$@"; printf '%s\n' '---' '' '# SPEC'; } > "$f"
}

test_file() {
  mkdir -p "$(dirname "$1")"
  echo "def test_ac1_x(): assert False" > "$1"
}

# good: thay đổi hợp lệ cho issue 4, chưa tạo patch.
good() {
  work
  spec_file "$W/spec/4.md"
  test_file "$W/tests/acceptance/4/test_a.py"
}

# index_patch <mode> <sha> <đường dẫn>: thêm mục không cần file trên đĩa rồi tạo patch.
index_patch() {
  git -C "$W" add -A
  git -C "$W" update-index --add --cacheinfo "$1,$2,$3"
  git -C "$W" diff --cached --binary --ignore-submodules=none HEAD > "$P"
}

check() { run "$CHECK" "${MODE:-plan}" "${ISSUE:-4}" "${SIZE:-S}" "$P" "$R"; }

# rejected <chuỗi trong lý do>
rejected() {
  check
  echo "status=$status"
  echo "$output"
  [ "$status" -eq 7 ] || return 1
  grep -qF -- "$1" <<<"$output"
}

accepted() {
  check
  echo "status=$status"
  echo "$output"
  [ "$status" -eq 0 ]
}

# --- hợp lệ ---

@test "patch hợp lệ: thoát 0, không sửa repo" {
  good; mkpatch
  objects_before="$(find "$R/.git/objects" -type f | sort)"
  accepted
  [ -z "$(git -C "$R" status --porcelain)" ] || return 1
  [ ! -e "$R/spec/4.md" ] || return 1
  [ "$(find "$R/.git/objects" -type f | sort)" = "$objects_before" ]
}

@test "tên file có dấu cách và tiếng Việt: chấp nhận" {
  good
  test_file "$W/tests/acceptance/4/kiểm thử/test_bỏ dấu.py"
  mkpatch
  accepted
}

@test "front-matter có id trong ngoặc kép và chú thích: chấp nhận" {
  good
  spec_file "$W/spec/4.md" 'id: "4"' 'status: approved   # chưa cài đặt' 'size: S            # S | M'
  mkpatch
  accepted
}

# --- tham số ---

@test "thiếu tham số hoặc tham số sai: thoát 2" {
  good; mkpatch
  run "$CHECK" plan 4 S "$P"
  [ "$status" -eq 2 ] || return 1
  MODE=other check
  [ "$status" -eq 2 ] || return 1
  ISSUE='4/..' check
  [ "$status" -eq 2 ] || return 1
  ISSUE='*' check
  [ "$status" -eq 2 ] || return 1
  SIZE=X check
  [ "$status" -eq 2 ]
}

@test "cỡ được duyệt là M: từ chối ở plan" {
  good; mkpatch
  SIZE=M rejected 'cỡ S'
}

# --- patch rỗng, hỏng, repo sai ---

@test "patch rỗng: từ chối" {
  : > "$P"
  rejected 'rỗng'
}

@test "patch rác: từ chối" {
  echo 'khong phai patch' > "$P"
  rejected 'git'
}

@test "không có file patch: từ chối" {
  rejected 'patch'
}

@test "patch không áp được: từ chối" {
  work
  echo 'khác' > "$W/src/app.ts"
  git -C "$W" commit -qam x
  echo 'khác nữa' > "$W/src/app.ts"
  spec_file "$W/spec/4.md"
  test_file "$W/tests/acceptance/4/test_a.py"
  mkpatch
  rejected 'không áp được'
}

@test "working tree không sạch làm patch không áp được: từ chối" {
  good; mkpatch
  spec_file "$R/spec/4.md"
  rejected 'không áp được'
}

@test "repo là thư mục con: từ chối (git apply sẽ lặng lẽ bỏ qua file ngoài)" {
  good; echo evil > "$W/src/app.ts"; mkpatch
  run "$CHECK" plan 4 S "$P" "$R/spec"
  [ "$status" -eq 7 ]
}

@test "repo không phải git: từ chối" {
  good; mkpatch
  mkdir "$BATS_TEST_TMPDIR/plain"
  run "$CHECK" plan 4 S "$P" "$BATS_TEST_TMPDIR/plain"
  [ "$status" -eq 7 ]
}

# --- phạm vi đường dẫn ---

@test "file ngoài vùng cho phép: từ chối" {
  good; echo evil >> "$W/.github/workflows/ci.yml"; mkpatch
  rejected '.github/workflows/ci.yml'
}

@test "xoá file ngoài vùng cho phép: từ chối" {
  good; rm "$W/src/app.ts"; mkpatch
  rejected 'src/app.ts'
}

@test "issue 4 không được ghi vào thư mục của issue 42" {
  good; test_file "$W/tests/acceptance/42/test_a.py"; mkpatch
  rejected 'tests/acceptance/42/test_a.py'
}

@test "issue 4 không được ghi spec/42.md" {
  good; spec_file "$W/spec/42.md"; mkpatch
  rejected 'spec/42.md'
}

@test "hoa thường khác: SPEC/4.md và Tests/ bị từ chối" {
  good; mkpatch
  blob="$(git -C "$W" hash-object -w "$W/spec/4.md")"
  index_patch 100644 "$blob" SPEC/4.md
  rejected 'SPEC/4.md'
  index_patch 100644 "$blob" Tests/acceptance/4/test_b.py
  rejected 'Tests/acceptance/4/test_b.py'
}

@test "file tests/acceptance/4 (không phải thư mục): từ chối" {
  work
  spec_file "$W/spec/4.md"
  test_file "$W/tests/acceptance/4"
  mkpatch
  rejected 'tests/acceptance/4'
}

@test "tên file có xuống dòng: từ chối, không chèn được lệnh workflow" {
  good
  test_file "$W/tests/acceptance/4/a"$'\n'"::error::x.py"
  mkpatch
  rejected 'ký tự'
  ! grep -q '^::' <<<"$output" || return 1
}

@test "tên file có tab: từ chối" {
  good; test_file "$W/tests/acceptance/4/a"$'\t'"b.py"; mkpatch
  rejected 'ký tự'
}

@test "tên file có ngoặc kép hoặc gạch chéo ngược: từ chối" {
  good; test_file "$W/tests/acceptance/4/a\"b.py"; mkpatch
  rejected 'ký tự'
  rm "$W/tests/acceptance/4/a\"b.py"
  test_file "$W/tests/acceptance/4/a\\b.py"; mkpatch
  rejected 'ký tự'
}

@test "đường dẫn có ..: từ chối" {
  cat > "$P" <<'EOF'
diff --git a/tests/acceptance/4/../../../x b/tests/acceptance/4/../../../x
new file mode 100644
--- /dev/null
+++ b/tests/acceptance/4/../../../x
@@ -0,0 +1 @@
+x
EOF
  rejected '..'
}

# git apply -p1 cắt "/" đầu, nên đường dẫn tuyệt đối thành tương đối và rơi ngoài vùng cho phép.
@test "đường dẫn tuyệt đối: từ chối, không ghi ra ngoài" {
  cat > "$P" <<EOF
--- /dev/null
+++ $BATS_TEST_TMPDIR/abs
@@ -0,0 +1 @@
+x
EOF
  rejected 'ngoài vùng cho phép'
  [ ! -e "$BATS_TEST_TMPDIR/abs" ]
}

@test "trong thư mục test chỉ nhận *.test.ts và test_*.py" {
  for name in CLAUDE.md AGENTS.md .mcp.json .gitattributes conftest.py helper.ts x.test.ts.sh sub/a_test.py; do
    good
    test_file "$W/tests/acceptance/4/$name"
    mkpatch
    rejected "tests/acceptance/4/$name"
  done
}

@test "thành phần bắt đầu bằng dấu chấm: từ chối" {
  for name in .claude/test_x.py a/.hidden/b.test.ts .x.test.ts; do
    good
    test_file "$W/tests/acceptance/4/$name"
    mkpatch
    rejected "tests/acceptance/4/$name"
  done
}

@test "*.test.ts và test_*.py ở thư mục con: chấp nhận" {
  good
  test_file "$W/tests/acceptance/4/sub/a.test.ts"
  test_file "$W/tests/acceptance/4/sub/test_b.py"
  mkpatch
  accepted
}

@test "SPEC đã có ở HEAD: plan từ chối sửa" {
  spec_file "$R/spec/4.md"; commit_base
  good
  echo 'thêm' >> "$W/spec/4.md"
  mkpatch
  rejected 'đã có'
}

# --- đổi tên, sao chép ---

@test "đổi tên từ vùng cấm vào vùng cho phép: từ chối" {
  good
  git -C "$W" mv src/app.ts tests/acceptance/4/app.ts
  mkpatch
  grep -q '^rename from' "$P"
  rejected 'src/app.ts'
}

@test "đổi tên từ vùng cho phép ra vùng cấm: từ chối" {
  test_file "$R/tests/acceptance/4/old.py"; commit_base
  work
  spec_file "$W/spec/4.md"
  test_file "$W/tests/acceptance/4/test_a2.py"
  git -C "$W" mv tests/acceptance/4/old.py src/new.py
  mkpatch
  grep -q '^rename to' "$P"
  rejected 'src/new.py'
}

@test "sao chép từ vùng cấm vào vùng cho phép: từ chối" {
  good; mkpatch
  cat >> "$P" <<'EOF'
diff --git a/src/app.ts b/tests/acceptance/4/copy.ts
similarity index 100%
copy from src/app.ts
copy to tests/acceptance/4/copy.ts
EOF
  rejected 'src/app.ts'
}

# --- loại file và quyền ---

@test "file binary: từ chối" {
  good; printf 'a\0b' > "$W/tests/acceptance/4/x.bin"; mkpatch
  rejected 'binary'
}

# attrs <dòng...>: repo có .gitattributes ở base. Patch vẫn dạng chữ như bước "Tạo patch".
attrs() { printf '%s\n' "$@" > "$R/.gitattributes"; commit_base; }
text_patch() {
  mkdir -p "$W/.git/info"
  echo '* !diff' > "$W/.git/info/attributes"
  mkpatch
}

@test "plan: .gitattributes -diff hoặc binary không làm file chữ thành binary, NUL vẫn bị từ chối" {
  for a in '*.ts -diff' 'tests/** binary' '*.ts diff' '* text eol=crlf'; do
    echo "== $a"
    attrs "$a"
    good
    echo 'test stub' > "$W/tests/acceptance/4/a.test.ts"
    text_patch
    ! grep -q 'GIT binary patch' "$P" || return 1
    accepted || return 1
    printf 'a\0b\n' > "$W/tests/acceptance/4/b.test.ts"
    # Dạng binary, rồi dạng chữ (--text)
    text_patch
    rejected 'file binary: tests/acceptance/4/b.test.ts' || return 1
    git -C "$W" diff --cached --text HEAD > "$P"
    rejected 'file binary: tests/acceptance/4/b.test.ts' || return 1
  done
}

@test "build: .gitattributes -diff hoặc binary không làm file chữ thành binary, NUL vẫn bị từ chối" {
  for a in '*.ts -diff' 'tests/** binary' '*.ts diff'; do
    echo "== $a"
    attrs "$a"
    build_good
    mkdir -p "$W/tests/unit"
    echo 'test stub' > "$W/tests/unit/a.test.ts"
    text_patch
    accepted || return 1
    printf 'a\0b\n' > "$W/tests/unit/b.test.ts"
    text_patch
    rejected 'file binary: tests/unit/b.test.ts' || return 1
    git -C "$W" diff --cached --text HEAD > "$P"
    rejected 'file binary: tests/unit/b.test.ts' || return 1
  done
}

@test "build: .gitattributes không làm sai số dòng tính vào cỡ S" {
  attrs '*.ts -diff'
  build_good
  mkdir -p "$W/tests/unit"
  seq 1 200 > "$W/tests/unit/a.test.ts"
  text_patch
  rejected 'dòng thêm và xoá'
}

@test "NUL trong hunk dạng text: từ chối" {
  good; printf 'a\0b\n' > "$W/tests/acceptance/4/x.py"
  git -C "$W" add -A
  git -C "$W" diff --cached --text HEAD > "$P"
  rejected 'binary'
}

@test "symlink: từ chối" {
  good; ln -s ../../../.github "$W/tests/acceptance/4/link"; mkpatch
  rejected 'symlink'
}

@test "submodule: từ chối" {
  good
  index_patch 160000 "$(git -C "$R" rev-parse HEAD)" tests/acceptance/4/sub
  rejected 'submodule'
}

@test "submodule bị .gitmodules bảo ignore: vẫn từ chối" {
  printf '[submodule "s"]\n\tpath = tests/acceptance/4/sub\n\turl = ./x\n\tignore = all\n' > "$R/.gitmodules"
  commit_base
  good
  index_patch 160000 "$(git -C "$R" rev-parse HEAD)" tests/acceptance/4/sub
  rejected 'submodule'
}

@test "tạo file thực thi: từ chối" {
  good; chmod +x "$W/tests/acceptance/4/test_a.py"; mkpatch
  rejected 'thực thi'
}

@test "đổi quyền file có sẵn: từ chối" {
  test_file "$R/tests/acceptance/4/old.py"; commit_base
  good; chmod +x "$W/tests/acceptance/4/old.py"; mkpatch
  rejected 'quyền'
}

# --- ghi xuyên symlink có sẵn ---

@test "thư mục của issue là symlink có sẵn: ghi xuyên qua bị từ chối" {
  ln -s ../../.github "$R/tests/acceptance/4"; commit_base
  cat > "$P" <<'EOF'
diff --git a/tests/acceptance/4/x.yml b/tests/acceptance/4/x.yml
new file mode 100644
--- /dev/null
+++ b/tests/acceptance/4/x.yml
@@ -0,0 +1 @@
+x
EOF
  rejected 'xuyên'
  [ ! -e "$R/.github/x.yml" ]
}

@test "SPEC là symlink có sẵn: sửa đích symlink bị từ chối" {
  ln -s _TEMPLATE.md "$R/spec/4.md"; commit_base
  work
  test_file "$W/tests/acceptance/4/test_a.py"
  blob="$(printf '../.github/workflows/ci.yml' | git -C "$W" hash-object -w --stdin)"
  index_patch 120000 "$blob" spec/4.md
  rejected 'symlink'
}

# --- bắt buộc đủ cả hai và nội dung SPEC ---

@test "thiếu SPEC: từ chối" {
  work; test_file "$W/tests/acceptance/4/test_a.py"; mkpatch
  rejected 'thiếu spec/4.md'
}

@test "thiếu test: từ chối" {
  work; spec_file "$W/spec/4.md"; mkpatch
  rejected 'thiếu test'
}

@test "SPEC bị xoá không tính là có" {
  spec_file "$R/spec/4.md"; commit_base
  work
  rm "$W/spec/4.md"
  test_file "$W/tests/acceptance/4/test_a.py"
  mkpatch
  rejected 'thiếu spec/4.md'
}

# bad_spec <dòng front-matter...>
bad_spec() {
  [ -d "$W" ] || good
  spec_file "$W/spec/4.md" "$@"
  mkpatch
  rejected 'SPEC'
}

@test "status khác approved: từ chối" {
  bad_spec 'id: 4' 'status: done' 'size: S'
  bad_spec 'id: 4' 'status: "approved"' 'size: S'
  bad_spec 'id: 4' 'status: approvedx' 'size: S'
}

@test "id sai, id là tiền tố, id thiếu: từ chối" {
  bad_spec 'id: 42' 'status: approved' 'size: S'
  bad_spec 'id: "4x"' 'status: approved' 'size: S'
  bad_spec 'status: approved' 'size: S'
}

@test "size khác S: từ chối" {
  bad_spec 'id: 4' 'status: approved' 'size: M'
  bad_spec 'id: 4' 'status: approved'
}

@test "hai dòng status, kể cả thụt lề: từ chối" {
  bad_spec 'id: 4' 'status: approved' 'status: done' 'size: S'
  bad_spec 'id: 4' '  status: done' 'status: approved' 'size: S'
  bad_spec 'id: 4' 'status: approved' 'Status: done' 'size: S'
  bad_spec 'id: 4' 'status: approved' 'size: S' 'extra: 1'
}

@test "front-matter giả: không ở dòng đầu, hoặc không đóng" {
  good
  printf '%s\n' '# SPEC' '---' 'id: 4' 'status: approved' 'size: S' '---' > "$W/spec/4.md"
  mkpatch
  rejected 'front-matter'
  printf '%s\n' '---' 'id: 4' 'status: approved' 'size: S' > "$W/spec/4.md"
  mkpatch
  rejected 'front-matter'
}

# acceptance_report.py đọc universal newlines: CR đơn trong chú thích thành một dòng status mới.
@test "CR giấu dòng status trong chú thích: từ chối" {
  bad_spec $'id: 4 # x\rstatus: done' 'status: approved' 'size: S'
}

# --- lỗi công cụ thành từ chối ---

# broken_git <tham số làm git giả thất bại>
broken_git() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do [[ "\$a" == "$1" ]] && exit 128; done
exec "$(command -v git)" "\$@"
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/git"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" check
  echo "$1 -> $status: $output"
  [ "$status" -eq 7 ]
}

@test "git lỗi ở bất kỳ bước nào: từ chối" {
  good; mkpatch
  for sub in rev-parse --numstat -R --summary read-tree --cached hash-object diff-index ls-tree cat-file --check; do
    broken_git "$sub"
  done
}

# --- chế độ build (W011-1) ---

# build_good: thay đổi code hợp lệ, SPEC và test chấp nhận của issue 4 đã có ở HEAD.
build_good() {
  export MODE=build
  if [ ! -e "$R/spec/4.md" ]; then
    spec_file "$R/spec/4.md"
    test_file "$R/tests/acceptance/4/test_a.py"
    commit_base
  fi
  work
  echo 'export const b = 2;' >> "$W/src/app.ts"
  mkdir -p "$W/tests/unit"
  echo 'x' > "$W/tests/unit/app.test.ts"
}

# put <đường dẫn>: ghi thêm vào file trong bản làm việc.
put() { mkdir -p "$(dirname "$W/$1")"; echo x >> "$W/$1"; }

# build_forbids <đường dẫn...>: thêm từng file vào một patch hợp lệ thì bị từ chối vì chính file đó.
build_forbids() {
  local f
  for f in "$@"; do
    build_good; put "$f"; mkpatch
    rejected "chế độ build cấm sửa: $f"
  done
}

@test "build: sửa code và thêm unit test: chấp nhận, không sửa repo" {
  build_good; mkpatch
  accepted
  [ -z "$(git -C "$R" status --porcelain)" ]
}

@test "build: tên gần giống mục cấm vẫn được" {
  build_good; put src/ai/model.ts; put src/spec/parse.ts; mkpatch
  accepted
  build_good; put src/scripts/run.ts; put packages/a/tools/x.ts; mkpatch
  accepted
  build_good; put tools.ts; put toolset/x.ts; mkpatch
  accepted
  build_good; put docs/package.json.md; put src/tsconfig.ts; mkpatch
  accepted
}

@test "build cấm: SPEC và test chấp nhận" {
  build_forbids spec/4.md spec/42.md tests/acceptance/4/test_a.py tests/acceptance/4/test_moi.py
}

@test "build cấm: .github, .claude, .mcp.json và mọi thành phần ẩn" {
  build_forbids .github/workflows/ci.yml .claude/settings.json .mcp.json src/.claude/settings.json \
    .gitattributes src/.gitattributes .gitmodules .npmrc src/.npmrc .tool-versions .prettierrc.json \
    .eslintrc.json .coveragerc .env
}

@test "build cấm: chỉ dẫn agent và CODEOWNERS ở mọi thư mục" {
  build_forbids CLAUDE.md AGENTS.md CODEOWNERS src/CLAUDE.md src/AGENTS.md docs/CODEOWNERS \
    CLAUDE.local.md AGENTS.override.md
}

@test "build cấm: scripts, tools và ai ở gốc" {
  build_forbids scripts/ai/x.sh scripts/db-migrate.ts tools/lint.mjs tools/docs/build.ts ai/models.json
}

@test "build cấm: khai báo thư viện, lockfile, script cài đặt" {
  build_forbids package.json package-lock.json pyproject.toml uv.lock src/package.json src/pyproject.toml \
    npm-shrinkwrap.json yarn.lock pnpm-lock.yaml pnpm-workspace.yaml bun.lock bun.lockb poetry.lock uv.toml \
    requirements.txt requirements-dev.txt setup.py setup.cfg binding.gyp node_modules/a/index.js \
    src/node_modules/zod/index.js
}

@test "build cấm: cấu hình test, lint, typecheck" {
  build_forbids vitest.config.ts vitest.workspace.ts vitest.setup.ts vite.config.mts eslint.config.js \
    prettier.config.mjs postcss.config.js tsconfig.json tsconfig.base.json src/tsconfig.json jsconfig.json \
    conftest.py tests/unit/conftest.py pytest.ini pytest.toml tox.ini ruff.toml pyrightconfig.json mypy.ini
}

@test "build cấm: module Python tự nạp khi khởi động" {
  build_forbids sitecustomize.py src/usercustomize.py src/x.pth
}

@test "build: hoa thường khác vẫn bị cấm" {
  for f in .GitHub/workflows/x.yml Spec/9.md TESTS/Acceptance/4/test_b.py Package.JSON src/claude.MD AI/x Tools/x.mjs VITEST.config.ts; do
    build_good
    index_patch 100644 "$(git -C "$W" hash-object -w "$W/src/app.ts")" "$f"
    rejected "chế độ build cấm sửa: $f"
  done
}

@test "build: patch xoá test chấp nhận: từ chối" {
  build_good
  git -C "$W" add -A
  git -C "$W" update-index --force-remove tests/acceptance/4/test_a.py
  git -C "$W" diff --cached --binary HEAD > "$P"
  grep -q '^deleted file' "$P"
  rejected 'cấm sửa: tests/acceptance/4/test_a.py'
}

@test "build: đổi tên từ hoặc tới file cấm: từ chối" {
  build_good; git -C "$W" mv spec/4.md src/old.md; mkpatch
  grep -q '^rename from spec/4.md' "$P"
  rejected 'cấm sửa: spec/4.md'
  build_good; git -C "$W" mv src/app.ts conftest.py; mkpatch
  rejected 'cấm sửa: conftest.py'
  build_good; mkdir "$W/tools"; git -C "$W" mv src/app.ts tools/app.ts; mkpatch
  grep -q '^rename to tools/app.ts' "$P"
  rejected 'cấm sửa: tools/app.ts'
  mkdir "$R/tools"; seq 1 9 > "$R/tools/lint.mjs"; commit_base
  build_good; git -C "$W" mv tools/lint.mjs src/lint.mjs; mkpatch
  grep -q '^rename from tools/lint.mjs' "$P"
  rejected 'cấm sửa: tools/lint.mjs'
}

@test "build: các chốt chung vẫn áp dụng" {
  build_good; ln -s ../spec "$W/src/link"; mkpatch
  rejected 'symlink'
  build_good; index_patch 160000 "$(git -C "$R" rev-parse HEAD)" src/sub
  rejected 'submodule'
  build_good; printf 'a\0b' > "$W/src/x.bin"; mkpatch
  rejected 'binary'
  build_good; echo x > "$W/src/run.sh"; chmod +x "$W/src/run.sh"; mkpatch
  rejected 'thực thi'
  build_good; chmod +x "$W/src/app.ts"; mkpatch
  rejected 'quyền'
  build_good; put $'src/a\nb.ts'; mkpatch
  rejected 'ký tự'
  : > "$P"
  rejected 'rỗng'
}

@test "build: ghi xuyên symlink có sẵn: từ chối" {
  ln -s ../tests/acceptance "$R/src/link"
  build_good
  cat > "$P" <<'EOF'
diff --git a/src/link/4/test_z.py b/src/link/4/test_z.py
new file mode 100644
--- /dev/null
+++ b/src/link/4/test_z.py
@@ -0,0 +1 @@
+x
EOF
  rejected 'xuyên'
}

@test "build: git lỗi: từ chối" {
  build_good; mkpatch
  for sub in --numstat -R --summary read-tree --cached diff-index --check; do broken_git "$sub"; done
}

@test "build: 4 file (cộng SPEC là 5) được, 5 file bị từ chối" {
  build_good; put src/c.ts; put src/d.ts; mkpatch
  accepted
  put src/e.ts; mkpatch
  rejected '6 file'
}

@test "build: 148 dòng (cộng SPEC là 150) được, 149 dòng bị từ chối" {
  build_good   # hai dòng thêm
  seq 1 146 > "$W/src/big.ts"; mkpatch
  accepted
  seq 1 147 > "$W/src/big.ts"; mkpatch
  rejected '151 dòng'
}

@test "build: dòng xoá cũng tính vào giới hạn" {
  seq 1 200 > "$R/src/big.ts"
  build_good; seq 148 200 > "$W/src/big.ts"; mkpatch
  rejected '151 dòng'
}

@test "build: cỡ M chưa nhận" {
  build_good; mkpatch
  SIZE=M rejected 'cỡ S'
}
