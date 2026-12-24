#!/usr/bin/env bats
# Kiểm scripts/ci/acceptance.sh: approved -> phải đỏ, done -> phải xanh.

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../../scripts/ci/acceptance.sh"
  export VITEST_CMD="$BATS_TEST_DIRNAME/fixtures/fake_runner.sh"
  export PYTEST_CMD="$BATS_TEST_DIRNAME/fixtures/fake_runner.sh"
  cd "$BATS_TEST_TMPDIR" || exit 1
  mkdir -p spec tests/acceptance
}

# make_case <id> <status> <ts|py> <exit-code>
make_case() {
  printf -- '---\nid: "%s"\nstatus: %s\n---\n# t\n\n## Acceptance criteria\n\n- [ ] **AC1**: t\n' "$1" "$2" > "spec/$1.md"
  mkdir -p "tests/acceptance/$1" "fake/$1"
  if [[ "$3" == ts ]]; then touch "tests/acceptance/$1/a.test.ts"; else touch "tests/acceptance/$1/test_a.py"; fi
  echo "$4" > "fake/$1/rc"
}

@test "không có thư mục acceptance thì đạt" {
  mv tests/acceptance tests/_none
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

@test "approved + test đỏ thì đạt" {
  make_case 12 approved ts 1
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

@test "approved + test xanh thì trượt (test tự xác nhận)" {
  make_case 12 approved py 0
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"đã xanh"* ]] || return 1
}

@test "approved + pytest lỗi thu thập (rc 2) thì trượt" {
  make_case 12 approved py 2
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"lỗi thu thập"* ]] || return 1
}

@test "done + test xanh thì đạt" {
  make_case 7 done py 0
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

@test "done + test đỏ thì trượt" {
  make_case 7 done ts 1
  run "$SCRIPT"
  [ "$status" -eq 1 ]
}

@test "thiếu SPEC thì trượt" {
  mkdir -p tests/acceptance/99 && touch tests/acceptance/99/test_a.py
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"thiếu spec/99.md"* ]] || return 1
}

@test "status không hợp lệ thì trượt" {
  make_case 5 draft ts 1
  run "$SCRIPT"
  [ "$status" -eq 1 ]
}

@test "thư mục không có test thì trượt" {
  mkdir -p tests/acceptance/5
  printf -- '---\nstatus: approved\n---\n' > spec/5.md
  run "$SCRIPT"
  [ "$status" -eq 1 ]
}

@test "file test lồng thư mục con vẫn được tìm thấy" {
  make_case 8 done py 0
  mkdir -p tests/acceptance/8/sub && mv tests/acceptance/8/test_a.py tests/acceptance/8/sub/
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

# spec <id> <status> <số AC...>
spec() {
  local id=$1 st=$2 n
  shift 2
  {
    printf -- '---\nid: "%s"\nstatus: %s\n---\n\n## Acceptance criteria\n\n' "$id" "$st"
    for n in "$@"; do printf -- '- [ ] **AC%s**: t\n' "$n"; done
  } > "spec/$id.md"
}
# xml <file> <classname> <tên test> [thân]
xml() { printf '<testsuites><testsuite><testcase classname="%s" name="%s">%s</testcase></testsuite></testsuites>' "$2" "$3" "${4:-}" > "$1"; }
ASSERT='<failure message="x" type="AssertionError"/>'

@test "có spec nhưng không có thư mục test thì trượt" {
  spec 7 approved 1
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"7: không có file test"* ]] || return 1
}

@test "_TEMPLATE.md và .gitkeep được bỏ qua, hai bên rỗng thì đạt" {
  : > spec/_TEMPLATE.md
  : > spec/.gitkeep
  : > tests/acceptance/.gitkeep
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

@test "tên không phải số là lỗi, không chạy gì và không chèn được lệnh" {
  export ARGS_LOG="$PWD/args"
  mkdir -p "tests/acceptance/abc" && touch tests/acceptance/abc/test_a.py
  : > "spec/$(printf 'x\n::error::y').md"
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"tên không hợp lệ 'abc' (id phải là số, không có 0 ở đầu)"* ]] || return 1
  [ ! -e "$ARGS_LOG" ]
  run grep -c '^::error::y' <<<"$output"
  [ "$output" = 0 ]
}

@test "import hỏng ở Vitest (XML thật) thì trượt" {
  make_case 1 approved ts 1
  sed 's#t/import\.test\.ts#tests/acceptance/1/a.test.ts#g' "$BATS_TEST_DIRNAME/fixtures/junit/vitest-import.xml" > fake/1/ts.xml
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"(error) không được phép"* ]] || return 1
  [[ "$output" == *"1: test chấp nhận lỗi import hoặc cấu hình"* ]] || return 1
}

@test "AC2 không có test thì trượt" {
  make_case 3 approved py 1
  spec 3 approved 1 2
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"3: AC2: không có test"* ]] || return 1
  [[ "$output" != *"lỗi import hoặc cấu hình"* ]] || return 1
}

@test "công cụ không tạo XML thì trượt, dù rc 0 hay 1" {
  for rc in 0 1; do
    make_case 4 approved py "$rc"
    touch fake/4/noxml
    run "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"4: pytest không tạo báo cáo"* ]] || return 1
  done
}

@test "SPEC có cả TS và Python: gộp hai XML" {
  make_case 6 approved ts 1
  touch tests/acceptance/6/test_a.py
  spec 6 approved 1 2
  xml fake/6/ts.xml tests/acceptance/6/a.test.ts 'AC1: a' "$ASSERT"
  xml fake/6/py.xml tests.acceptance.6.test_a 'test_ac2_b' "$ASSERT"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

@test "vitest chỉ nhận đúng thư mục của id: dấu / cuối và loại tests/acceptance lồng" {
  export ARGS_LOG="$PWD/args"
  make_case 1 done ts 0
  make_case 10 done ts 0
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q -- '--exclude=\*\*/\*/tests/acceptance/\*\* tests/acceptance/1/ ' "$ARGS_LOG"
  grep -q -- ' tests/acceptance/10/ ' "$ARGS_LOG"
}

@test "output của công cụ nằm trong stop-commands với token ngẫu nhiên" {
  make_case 2 done py 0
  printf '::error::giả\n##[error]giả\nkhông xuống dòng' > fake/2/out
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  token=$(sed -n 's/^::stop-commands:://p' <<<"$output")
  [ "${#token}" -ge 32 ]
  inside=$(awk -v a="::stop-commands::$token" -v b="::$token::" '$0==a{on=1;next} $0==b{on=0} on' <<<"$output")
  [[ "$inside" == *"::error::giả"* && "$inside" == *"không xuống dòng"* ]] || return 1
  grep -qx "::$token::" <<<"$output"
  run "$SCRIPT"
  [[ "$output" != *"$token"* ]] || return 1
}

@test "thư mục XML tạm được xoá khi thoát" {
  export ARGS_LOG="$PWD/args"
  make_case 2 done py 0
  run "$SCRIPT"
  out=$(sed -n 's/.*--junitxml=//p' "$ARGS_LOG")
  [ -n "$out" ]
  [ ! -e "$(dirname "$out")" ]
}

@test "chạy được từ thư mục khác với script (gọi report theo đường dẫn script)" {
  make_case 9 done py 0
  run /bin/bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"mọi id đúng kỳ vọng"* ]] || return 1
}

# ── test sửa bộ chấm khi đang chạy ──

# hostile: chép script ra chỗ ghi được; mỗi lần công cụ test chạy thì $PWD/evil.sh chạy trước.
hostile() {
  mkdir -p ci bin
  cp "$BATS_TEST_DIRNAME"/../../scripts/ci/acceptance* ci/
  SCRIPT="$PWD/ci/acceptance.sh"
  printf '#!/usr/bin/env bash\n. "%s/evil.sh"\nexec "%s" "$@"\n' \
    "$PWD" "$BATS_TEST_DIRNAME/fixtures/fake_runner.sh" > runner
  chmod +x runner
  export VITEST_CMD="$PWD/runner" PYTEST_CMD="$PWD/runner"
  cat > evil.sh
}
# caught <mẫu>: thoát 1 đúng lý do, và evil.sh có chạy.
caught() {
  [ -e evil-ran ] && [ "$status" -eq 1 ] && grep -qF -- "$1" <<<"$output" || { echo "rc=$status $output"; return 1; }
}

@test "test ghi đè acceptance_report.py rồi để nó tự khôi phục: vẫn trượt" {
  hostile <<'E2'
touch evil-ran
cp ci/acceptance_report.py old.py
echo 'import shutil; shutil.copy("old.py", "ci/acceptance_report.py")' > ci/acceptance_report.py
E2
  make_case 12 approved ts 0
  run "$SCRIPT"
  caught "đã xanh"
}

@test "test ghi đè acceptance.sh đang chạy: vẫn trượt" {
  hostile <<'E2'
touch evil-ran
for ((i = 0; i < 3000; i++)); do echo 'exit 0'; done > ci/acceptance.sh
E2
  make_case 12 approved py 0
  run "$SCRIPT"
  caught "đã xanh"
}

@test "test sửa SPEC của mình hoặc của id sau: chấm theo SPEC đọc trước khi chạy" {
  hostile <<'E2'
touch evil-ran
for f in spec/*.md; do sed 's/^status: approved/status: done/' "$f" > tmp.md; cat tmp.md > "$f"; done
E2
  make_case 12 approved py 0
  run "$SCRIPT"
  caught "12: SPEC chưa cài đặt nhưng test chấp nhận đã xanh"
  make_case 12 approved py 1
  make_case 13 approved ts 0
  run "$SCRIPT"
  caught "13: SPEC chưa cài đặt nhưng test chấp nhận đã xanh"
}

@test "test bỏ bớt AC trong SPEC: vẫn đòi đủ AC" {
  hostile <<'E2'
touch evil-ran
grep -v AC2 spec/3.md > tmp.md; cat tmp.md > spec/3.md
E2
  make_case 3 approved py 1
  spec 3 approved 1 2
  run "$SCRIPT"
  caught "3: AC2: không có test"
}

@test "test đặt python3 giả vào PATH: không dùng để chấm" {
  hostile <<'E2'
touch evil-ran
printf '#!/bin/sh\nexit 0\n' > bin/python3; chmod +x bin/python3
E2
  make_case 12 approved ts 0
  PATH="$PWD/bin:$PATH" run "$SCRIPT"
  caught "đã xanh"
}

# ── mọi file trong tests/acceptance phải là test hợp lệ và phải được chạy ──

# put <đường dẫn...>: tạo file rỗng, kể cả thư mục cha.
put() { local f; for f in "$@"; do mkdir -p "$(dirname "$f")"; : > "$f"; done; }
# blocked <mẫu>: thoát 1 và có dòng ::error:: chứa mẫu.
blocked() { [ "$status" -eq 1 ] && grep '^::error::' <<<"$output" | grep -qF -- "$1" || { echo "rc=$status $output"; return 1; }; }

@test "file lạ cạnh test hợp lệ: trượt, nêu đường dẫn và chỗ nên đặt" {
  A=tests/acceptance/1
  for f in ac1_test.py c.test.tsx c.test.js a.spec.ts conftest.py helper.ts data.json A.TEST.TS .an/test_b.py .test_b.py; do
    make_case 1 done py 0
    put "$A/$f"
    run "$SCRIPT"
    blocked "$A/$f: "
    blocked "đặt ngoài tests/acceptance"
    rm -r "$A"
  done
}

@test "approved: file lạ cũng trượt" {
  make_case 1 approved py 1
  put tests/acceptance/1/c.test.js
  run "$SCRIPT"
  blocked "tests/acceptance/1/c.test.js: "
}

@test "test nằm ngoài thư mục id: trượt dù không có SPEC nào" {
  for f in x.test.ts test_a.py .5/test_a.py; do
    put "tests/acceptance/$f"
    run "$SCRIPT"
    blocked "tests/acceptance/$f: "
    rm "tests/acceptance/$f"
  done
}

@test "id có số 0 ở đầu: trượt, không gộp với id thật" {
  make_case 1 done ts 0
  put tests/acceptance/01/a.test.ts
  run "$SCRIPT"
  blocked "tên không hợp lệ '01'"
  rm -r tests/acceptance/01
  cp spec/1.md spec/01.md
  run "$SCRIPT"
  blocked "tên không hợp lệ '01'"
}

@test "SPEC nằm sai chỗ: trượt" {
  for f in con/7.md .7.md 7.MD; do
    put "spec/$f"
    run "$SCRIPT"
    blocked "spec/$f: "
    rm "spec/$f"
  done
}

@test "tên SPEC có ký tự điều khiển: trượt, không gộp vào id khác" {
  make_case 1 done py 0
  for f in $'spec/1\n.md' $'spec/2\r.md'; do
    put "$f"
    run "$SCRIPT"
    blocked "?.md: SPEC phải là spec/<id>.md"
    rm "$f"
  done
}

# front <dòng front-matter>: SPEC 1 có AC1, test đã xanh.
front() {
  make_case 1 done py 0
  printf -- '---\n%b\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: t\n' "$1" >spec/1.md
}

@test "status khai báo hai lần hoặc sai dạng: trượt, không tự chọn một giá trị" {
  # Bộ chấm tách cả khoảng trắng Unicode và CR đơn, nên từng đọc ra done trong khi script đọc ra approved.
  for lines in 'status:\xc2\xa0done\nstatus: approved' 'x: 1\rstatus: done\nstatus: approved' \
    'status: done\nstatus: approved' 'status: done\nstatus: done' 'status:\xc2\xa0done' ' status: done' 'status:  done' 'status: done\r'; do
    front "$lines"
    run "$SCRIPT"
    blocked "1: status không hợp lệ" || { echo "$lines"; return 1; }
  done
}

@test "status đúng dạng, có hoặc không có chú thích: vẫn đạt" {
  for lines in 'status: done' 'id: 1\nstatus: done   # đã cài đặt: phải xanh\nsize: S'; do
    front "$lines"
    run "$SCRIPT"
    [ "$status" -eq 0 ] || { echo "$lines: $output"; return 1; }
  done
  make_case 1 'approved   # test phải đỏ' py 1
  run "$SCRIPT"
  [ "$status" -eq 0 ]
}

@test "status sai không chèn được lệnh vào log" {
  front 'status: x\r::warning::chen'
  run "$SCRIPT"
  blocked "1: status không hợp lệ"
  [[ "$output" != *$'\r'* ]] || return 1
}

@test "symlink trong tests/acceptance: trượt" {
  make_case 1 done py 0
  put khac/test_b.py
  ln -s ../../../khac tests/acceptance/1/con
  run "$SCRIPT"
  blocked "tests/acceptance/1/con: "
  rm tests/acceptance/1/con
  ln -s ../../../khac/test_b.py tests/acceptance/1/test_c.py
  run "$SCRIPT"
  blocked "tests/acceptance/1/test_c.py: "
  rm tests/acceptance/1/test_c.py
  ln -s ../../khac tests/acceptance/2
  run "$SCRIPT"
  blocked "tests/acceptance/2: "
}

@test "tests/acceptance là symlink hoặc file: trượt" {
  rmdir tests/acceptance
  put khac/x.test.ts
  ln -s ../khac tests/acceptance
  run "$SCRIPT"
  blocked "tests/acceptance phải là thư mục thật"
  rm tests/acceptance
  : > tests/acceptance
  run "$SCRIPT"
  blocked "tests/acceptance phải là thư mục thật"
}

@test "tên file có xuống dòng: trượt, không chèn được lệnh" {
  make_case 1 done py 0
  put "$(printf 'tests/acceptance/1/x\n::error::y/test_b.py')"
  run "$SCRIPT"
  blocked "chỉ nhận"
  run grep -c '^::error::y' <<<"$output"
  [ "$output" = 0 ]
}

@test ".gitkeep ở gốc và __pycache__ được bỏ qua" {
  make_case 1 done py 0
  put tests/acceptance/.gitkeep tests/acceptance/1/__pycache__/test_a.cpython-314.pyc
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  put tests/acceptance/1/__pycache__/test_b.py
  mkdir -p fake/1; xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t
  run "$SCRIPT"
  blocked "1: SPEC đã done"
}

@test "công cụ bỏ qua một file (vd build/ với pytest): trượt" {
  make_case 1 done py 0
  put tests/acceptance/1/build/test_b.py
  xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  grep -qF '1: không được chạy hoặc không có test: tests/acceptance/1/build/test_b.py' <<<"$output"
}

@test "báo cáo có test của thư mục khác: trượt" {
  make_case 1 approved ts 1
  xml fake/1/ts.xml e2e-tests/acceptance/1/z.test.ts 'AC1: t' "$ASSERT"
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  grep -qF '1: test không thuộc file nào của id này: e2e-tests/acceptance/1/z.test.ts' <<<"$output"
}

@test "SPEC có cả TS và Python: mỗi báo cáo chỉ so với file của công cụ đó" {
  make_case 6 done ts 0
  put tests/acceptance/6/test_a.py
  xml fake/6/ts.xml tests.acceptance.6.test_a 'AC1: t'
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  grep -qF '6: không được chạy hoặc không có test: tests/acceptance/6/a.test.ts' <<<"$output"
}

@test "pytest dừng giữa chừng (mã khác 0, 1) mà báo cáo vẫn đẹp: trượt" {
  for rc in 2 3 5; do
    make_case 1 done py "$rc"
    xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t
    run "$SCRIPT"
    blocked "1: pytest thoát mã $rc"
  done
}

@test "vitest loại thư mục có tên kết thúc bằng tests/acceptance ở nơi khác" {
  export ARGS_LOG="$PWD/args"
  make_case 1 done ts 0
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -qF -- '--exclude=**/?*tests/acceptance/** ' "$ARGS_LOG"
}

@test "pytest nhận --maxfail=0 để addopts không dừng sớm" {
  export ARGS_LOG="$PWD/args"
  make_case 1 done py 0
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q -- '--maxfail=0 ' "$ARGS_LOG"
}

@test "test tạo thêm file khi đang chạy: danh sách file đã đọc trước không đổi" {
  hostile <<'E2'
touch evil-ran
rm -f tests/acceptance/1/build/test_b.py
E2
  make_case 1 done py 0
  put tests/acceptance/1/build/test_b.py
  run "$SCRIPT"
  caught 'tests/acceptance/1/build/test_b.py'
}

@test "vitest nhận --bail=0 để cấu hình repo không dừng sớm" {
  export ARGS_LOG="$PWD/args"
  make_case 1 done ts 0
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q -- '--bail=0 ' "$ARGS_LOG"
}

@test "done: pytest thoát mã 1 mà báo cáo toàn pass thì trượt, kể cả khi có thêm Vitest" {
  make_case 1 done py 1
  xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t
  run "$SCRIPT"
  blocked '1: pytest thoát mã 1 nhưng báo cáo thì đạt'
  put tests/acceptance/1/a.test.ts
  xml fake/1/ts.xml tests/acceptance/1/a.test.ts 'AC1: t'
  run "$SCRIPT"
  blocked '1: pytest thoát mã 1 nhưng báo cáo thì đạt'
}

@test "approved chỉ có pytest: thoát mã 0 mà báo cáo có test đỏ thì trượt" {
  make_case 1 approved py 0
  xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t "$ASSERT"
  run "$SCRIPT"
  blocked '1: pytest thoát mã 0 nhưng báo cáo thì đạt'
}

@test "approved có cả Vitest và pytest: pytest thoát mã 0 hay 1 đều được" {
  local rc body
  for rc in 0 1; do
    make_case 1 approved py "$rc"
    put tests/acceptance/1/a.test.ts
    xml fake/1/ts.xml tests/acceptance/1/a.test.ts 'AC1: t' "$ASSERT"
    if [[ "$rc" == 0 ]]; then body=""; else body="$ASSERT"; fi
    xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t "$body"
    run "$SCRIPT"
    [ "$status" -eq 0 ]
  done
}

@test "mã thoát pytest trái báo cáo ở một id không làm id sau trượt" {
  make_case 1 done py 1
  xml fake/1/py.xml tests.acceptance.1.test_a test_ac1_t
  make_case 2 done py 0
  make_case 3 done ts 0
  run "$SCRIPT"
  blocked '1: pytest thoát mã 1'
  [ "$(grep -c '^::error::' <<<"$output")" -eq 1 ]
}
