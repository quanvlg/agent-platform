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
  mkdir -p "tests/acceptance/$1"
  if [[ "$3" == ts ]]; then touch "tests/acceptance/$1/a.test.ts"; else touch "tests/acceptance/$1/test_a.py"; fi
  echo "$4" > "tests/acceptance/$1/.rc"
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
  [[ "$output" == *"đã xanh"* ]]
}

@test "approved + pytest lỗi thu thập (rc 2) thì trượt" {
  make_case 12 approved py 2
  run "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"lỗi thu thập"* ]]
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
  [[ "$output" == *"thiếu spec/99.md"* ]]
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
