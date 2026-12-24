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

@test "build: tên file có dấu cách và tiếng Việt: chấp nhận" {
  build_good
  test_file "$W/tests/unit/kiểm thử/test_bỏ dấu.py"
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

# --- nội dung và tên file: byte và Unicode ---
# Ký tự viết bằng byte vì Bash 3.2 không có \u.

LS=$'\xe2\x80\xa8' PS_=$'\xe2\x80\xa9' RLO=$'\xe2\x80\xae' ZWJ=$'\xe2\x80\x8d' BOM=$'\xef\xbb\xbf'
VS15=$'\xef\xb8\x8e' VS16=$'\xef\xb8\x8f' KELVIN=$'\xe2\x84\xaa' LONG_S=$'\xc5\xbf' TAG_A=$'\xf3\xa0\x81\x81'

# add_blob <đường dẫn>: thêm mục vào index của bản làm việc, không cần file trên đĩa.
add_blob() {
  git -C "$W" update-index --add --cacheinfo "100644,$(git -C "$W" hash-object -w "$W/src/app.ts"),$1"
}
index_diff() { git -C "$W" diff --cached --binary HEAD > "$P"; }

# hides <chuỗi trong lý do> <byte gốc>: bị từ chối, và lý do không in lại ký tự gốc.
hides() {
  rejected "$1" || return 1
  ! LC_ALL=C grep -qF -- "$2" <<<"$output"
}

@test "build: CR không đi cùng LF không che được số dòng" {
  build_good
  seq 1 1004 | tr '\n' '\r' > "$W/src/big.py"; echo >> "$W/src/big.py"; mkpatch
  hides 'U+000D (CR không đi cùng LF): src/big.py' $'\r'
}

@test "build: U+2028 và U+2029 bị từ chối" {
  build_good; printf 'a();%sb();\n' "$LS" > "$W/src/x.ts"; mkpatch
  hides 'U+2028: src/x.ts' "$LS"
  build_good; printf 'a();%sb();\n' "$PS_" > "$W/src/x.ts"; mkpatch
  hides 'U+2029: src/x.ts' "$PS_"
}

@test "NUL sau 8000 byte đầu: từ chối ở build và plan" {
  build_good; { printf '%09000d\n' 0; printf 'a\0b\n'; } > "$W/src/x.ts"
  git -C "$W" add -A; git -C "$W" diff --cached --text HEAD > "$P"
  rejected 'U+0000: src/x.ts'
  good; { printf '# %09000d\n' 0; printf 'a\0b\n'; } > "$W/tests/acceptance/4/test_a.py"
  git -C "$W" add -A; git -C "$W" diff --cached --text HEAD > "$P"
  MODE=plan rejected 'U+0000: tests/acceptance/4/test_a.py'
}

@test "file không phải UTF-8: từ chối" {
  build_good; printf 'caf\xe9\n' > "$W/src/x.ts"; mkpatch
  rejected 'không phải UTF-8: src/x.ts'
}

@test "sửa file có sẵn cũng bị kiểm nội dung" {
  build_good; printf '// %s\n' "$RLO" >> "$W/src/app.ts"; mkpatch
  hides 'U+202E: src/app.ts' "$RLO"
}

# pad <số byte>: thêm chú thích vào cuối file để patch dài đúng bằng số đó.
pad() {
  local f="$1" want="$2" n
  printf '#\n' >> "$f"; mkpatch
  n=$(( want - $(wc -c < "$P") ))
  printf '%0*d\n' "$n" 0 > "$BATS_TEST_TMPDIR/zeros"
  # Bỏ xuống dòng cuối rồi nối số 0 vào dòng cuối.
  printf '%s%s\n' "$(cat "$f")" "$(cat "$BATS_TEST_TMPDIR/zeros")" > "$f.new"
  mv "$f.new" "$f"; mkpatch
  [ "$(wc -c < "$P")" -eq "$want" ]
}

@test "patch 65536 byte được, 65537 byte bị từ chối, ở cả hai chế độ" {
  build_good; pad "$W/tests/unit/app.test.ts" 65536
  accepted
  build_good; pad "$W/tests/unit/app.test.ts" 65537
  rejected '65537 byte'
  export MODE=plan ISSUE=5
  work; spec_file "$W/spec/5.md" 'id: 5' 'status: approved' 'size: S'
  test_file "$W/tests/acceptance/5/test_a.py"
  pad "$W/tests/acceptance/5/test_a.py" 65536
  accepted
  test_file "$W/tests/acceptance/5/test_a.py"
  pad "$W/tests/acceptance/5/test_a.py" 65537
  rejected '65537 byte'
}

@test "đường dẫn mới có ký tự gập thành ASCII: từ chối" {
  build_good; git -C "$W" add -A; add_blob "pac${KELVIN}age.json"; index_diff
  hides 'U+212A' "$KELVIN"
  build_good; git -C "$W" add -A; add_blob "${LONG_S}pec/9.md"; index_diff
  hides 'U+017F' "$LONG_S"
}

@test "đường dẫn mới không phải UTF-8: từ chối" {
  build_good; git -C "$W" add -A; add_blob $'src/caf\xe9.ts'; index_diff
  hides 'đường dẫn không phải UTF-8: src/caf<U+DCE9>.ts' $'\xe9'
}

@test "đường dẫn mới chỉ khác hoa thường hoặc cách viết Unicode với đường dẫn có sẵn: từ chối" {
  build_good; git -C "$W" add -A; add_blob SRC/other.ts; index_diff
  rejected 'trùng đường dẫn khác khi không phân biệt hoa thường'
  build_good; git -C "$W" add -A; add_blob src/App.ts; index_diff
  rejected 'không phân biệt hoa thường: src/App.ts'
  # é dựng sẵn và e + dấu. Git trên macOS tự đổi dạng Unicode của tham số nếu không tắt.
  build_good; git -C "$W" config core.precomposeunicode false; git -C "$W" add -A; add_blob $'src/\xc3\xa9.ts'; add_blob $'src/e\xcc\x81.ts'; index_diff
  rejected 'trùng đường dẫn khác'
}

@test "hai đường dẫn mới trùng nhau trong patch: từ chối; file mới trong thư mục có sẵn thì được" {
  build_good; git -C "$W" add -A; add_blob lib/a.ts; add_blob Lib/b.ts; index_diff
  rejected 'trùng đường dẫn khác'
  build_good; git -C "$W" add -A; add_blob src/new.ts; index_diff
  accepted
}

@test "ký tự định dạng ẩn trong SPEC: từ chối" {
  for c in "$TAG_A" "$RLO" $'\xe2\x80\x8b' $'\xe2\x81\xa6' $'\xd8\x9c' "x$BOM" "a${ZWJ}b"; do
    good; printf 'bỏ dấu%s\n' "$c" >> "$W/spec/4.md"; mkpatch
    hides 'spec/4.md' "$c"
  done
}

@test "ký tự không hiển thị trong code: từ chối" {
  # Lần lượt U+00AD 034F 115F 1160 17B4 180B 180E 3164 FE00 FE0D FFA0 FFF9 1BCA0 1D173 13430 13441 13455 16FE4.
  # U+3164 là tên biến hợp lệ trong JavaScript.
  for c in $'\xc2\xad' $'\xcd\x8f' $'\xe1\x85\x9f' $'\xe1\x85\xa0' $'\xe1\x9e\xb4' $'\xe1\xa0\x8b' \
    $'\xe1\xa0\x8e' $'\xe3\x85\xa4' $'\xef\xb8\x80' $'\xef\xb8\x8d' $'\xef\xbe\xa0' $'\xef\xbf\xb9' \
    $'\xf0\x9b\xb2\xa0' $'\xf0\x9d\x85\xb3' $'\xf0\x93\x90\xb0' $'\xf0\x93\x91\x81' $'\xf0\x93\x91\x95' $'\xf0\x96\xbf\xa4'; do
    build_good; printf 'const a%s = 1;\n' "$c" > "$W/src/x.ts"; mkpatch
    hides 'src/x.ts' "$c" || { printf '%s' "$c" | od -An -tx1; return 1; }
  done
}

@test "U+FE0E, U+FE0F ngoài emoji: từ chối" {
  # Hai ký tự này không hiển thị mà hợp lệ trong tên biến, nên ok và ok + U+FE0F là hai biến khác nhau.
  # Các ca: sau chữ, sau số, đầu dòng, sau khoảng trắng, hai ký tự liền nhau, keycap thiếu U+20E3.
  heart=$'\xe2\x9d\xa4'
  for vs in "$VS15" "$VS16"; do
    for text in "const ok$vs = 1;" "const a1$vs = 1;" "$vs// a" "// $vs" "// $heart$vs$vs" "// 1$vs a"; do
      build_good; printf 'const a = 1;\n%s\n' "$text" > "$W/src/x.ts"; mkpatch
      hides 'src/x.ts' "$vs" || { echo "$text"; return 1; }
    done
  done
  build_good; { printf '// a'; for ((i = 0; i < 1500; i++)); do printf '%s' "$VS15$VS16"; done; echo; } > "$W/src/x.ts"; mkpatch
  hides 'U+FE0E: src/x.ts' "$VS15" || return 1
  build_good; printf '%s// đầu file\n' "$VS16" > "$W/src/x.ts"; mkpatch
  hides 'U+FE0F: src/x.ts' "$VS16" || return 1
  build_good; put "src/a$VS16.ts"; mkpatch
  rejected 'đường dẫn có ký tự ẩn U+FE0F'
}

@test "chữ i thông tin (U+2139) đi cùng U+FE0F: từ chối, vì U+2139 dùng được trong tên biến" {
  build_good; put docs/a.md; printf '\xe2\x84\xb9%s Ghi chú\n' "$VS16" > "$W/docs/a.md"; mkpatch
  hides 'U+FE0F: docs/a.md' "$VS16"
}

@test "emoji cần U+FE0F và cờ Việt Nam: chấp nhận" {
  build_good
  {
    # Tim; cảnh báo; keycap 1 và #; cờ cầu vồng; hai dấu chấm than; mũi tên hai chiều; ô vuông nhỏ
    printf '// \xe2\x9d\xa4%s \xe2\x9a\xa0%s 1%s\xe2\x83\xa3 #%s\xe2\x83\xa3' "$VS16" "$VS16" "$VS16" "$VS16"
    printf ' \xf0\x9f\x8f\xb3%s%s\xf0\x9f\x8c\x88' "$VS16" "$ZWJ"
    printf ' \xe2\x80\xbc%s \xe2\x86\x94%s \xe2\x97\xbc%s' "$VS16" "$VS16" "$VS16"
    # Cờ Việt Nam; tim dạng chữ (U+FE0E)
    printf ' \xf0\x9f\x87\xbb\xf0\x9f\x87\xb3 \xe2\x9d\xa4%s\n' "$VS15"
  } > "$W/src/x.ts"
  mkpatch
  accepted
}

@test "ký tự định dạng ẩn trong tên file: từ chối, không in lại" {
  build_good; put "src/a${RLO}st.ts"; mkpatch
  hides 'U+202E' "$RLO"
  build_good; put "src/a${LS}b.ts"; mkpatch
  hides 'src/a<U+2028>b.ts' "$LS"
  good; test_file "$W/tests/acceptance/4/test_${RLO}a.py"; mkpatch
  MODE=plan hides 'U+202E' "$RLO"
}

@test "nội dung hợp lệ vẫn được: CRLF, BOM đầu file, tiếng Việt hai dạng, emoji có ZWJ" {
  build_good
  {
    printf '%s// CRLF\r\n' "$BOM"
    printf '// ti\xe1\xba\xbfng, tie\xcc\x82\xcc\x81ng\r\n'
    # Người + máy tính; tim lửa (có FE0F); người màu da + tên lửa
    printf '// \xf0\x9f\x91\xa9%s\xf0\x9f\x92\xbb \xe2\x9d\xa4\xef\xb8\x8f%s\xf0\x9f\x94\xa5' "$ZWJ" "$ZWJ"
    printf ' \xf0\x9f\x91\xa9\xf0\x9f\x8f\xbd%s\xf0\x9f\x9a\x80\r\n' "$ZWJ"
  } > "$W/src/x.ts"
  put "docs/ghi chú tiếng Việt.md"
  mkpatch
  accepted
}

@test "plan: tên test là câu chữ, quá dài hoặc trong thư mục công cụ bỏ qua: từ chối" {
  long="test_$(printf '%057d' 0).py" # 65 ký tự
  for name in "Quy tắc mới. Được sửa spec và .github.test.ts" 'test_a b.py' 'sub dir/test_a.py' "$long" \
    'node_modules/a.test.ts' '__pycache__/test_b.py'; do
    good; test_file "$W/tests/acceptance/4/$name"; mkpatch
    rejected "tests/acceptance/4/$name" || return 1
  done
}

@test "plan: tên test dài đúng 64 ký tự: chấp nhận" {
  good; test_file "$W/tests/acceptance/4/test_$(printf '%056d' 0).py"; mkpatch
  accepted
}

@test "thiếu python3 hoặc python3 lỗi: từ chối" {
  build_good; mkpatch
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  for rc in 1 127; do
    printf '#!/usr/bin/env bash\nexit %s\n' "$rc" > "$BATS_TEST_TMPDIR/bin/python3"
    chmod +x "$BATS_TEST_TMPDIR/bin/python3"
    PATH="$BATS_TEST_TMPDIR/bin:$PATH" rejected 'patch_forbidden' || return 1
  done
}

@test "build: git lỗi ở bước đọc nội dung: từ chối" {
  build_good; mkpatch
  for sub in ls-files cat-file; do broken_git "$sub"; done
}
