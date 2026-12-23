#!/usr/bin/env bats
# acceptance_report.py: phân loại JUnit theo từng AC (CONTRACTS §3).
# Fixture trong fixtures/junit sinh bằng Vitest 5.1.1 và pytest thật.

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../../scripts/ci/acceptance_report.py"
  F="$BATS_TEST_DIRNAME/fixtures/junit"
  T="$BATS_TEST_TMPDIR"
}

# spec <status> <số AC...>
spec() {
  local status=$1 n
  shift
  {
    printf -- '---\nid: "1"\nstatus: %s\nsize: S\n---\n\n## Acceptance criteria\n\n' "$status"
    for n in "$@"; do printf -- '- [ ] **AC%s**: Given / When / Then\n' "$n"; done
    printf '\n## AC → test\n| AC99 | x | y |\n- [ ] **AC98**: ngoài mục\n'
  } > "$T/spec.md"
}

# junit <file> <thân testsuite>
junit() { printf '<?xml version="1.0" encoding="utf-8"?><testsuites><testsuite name="s">%s</testsuite></testsuites>' "$2" > "$T/$1"; }
tc() { printf '<testcase classname="c" name="%s">%s</testcase>' "$1" "${2:-}"; }
ASSERT='<failure message="x" type="AssertionError"/>'

report() { run python3 "$SCRIPT" "$T/spec.md" "$@"; }
ok() { [ "$status" -eq 0 ] && [ -z "$output" ]; }
# rejected <mẫu regex>: thoát 1 và có dòng lý do khớp
rejected() { [ "$status" -eq 1 ] && grep -qE -- "$1" <<<"$output"; }
lacks() { if grep -qF -- "$1" <<<"$output"; then return 1; fi; }

# ── bảng phân loại, XML thật ──
@test "không có thẻ con = pass (vitest, pytest)" {
  spec done 1
  report "$F/vitest-pass.xml" "$F/pytest-pass.xml"
  ok
}

@test "vitest: failure type AssertionError = assert" {
  spec approved 1 2
  report "$F/vitest-assert.xml"
  ok
}

@test "pytest: failure message AssertionError/assert = assert" {
  spec approved 1 2
  report "$F/pytest-assert.xml"
  ok
}

@test "skipped = skip (vitest skip/todo, pytest skip/xfail)" {
  spec approved 1 2
  report "$F/vitest-skip.xml"
  rejected '^AC1: .*skip'
  rejected '^AC2: .*skip'
  report "$F/pytest-skip.xml"
  rejected '^AC1: .*skip'
  rejected '^AC2: .*skip'
}

@test "failure khác = error (TypeError)" {
  spec approved 1
  report "$F/vitest-typeerror.xml"
  rejected '^AC1: .*error'
  report "$F/pytest-typeerror.xml"
  rejected '^AC1: .*error'
}

@test "import hỏng = error (vitest failure type Error, pytest <error>)" {
  spec approved 1
  for f in vitest-import pytest-import; do
    report "$F/$f.xml"
    rejected 'error'
    rejected '^AC1: không có test'
  done
}

@test "file test rỗng không đạt" {
  spec approved 1
  report "$F/vitest-empty.xml"
  rejected 'error'
  report "$F/pytest-empty.xml"
  rejected 'không có test nào'
}

# ── bảng quyết định ──
@test "approved: AC thiếu test assert thì không đạt, dù test pass" {
  spec approved 1
  report "$F/vitest-pass.xml"
  rejected '^AC1: .*assert'
}

@test "approved: thêm test pass bên cạnh test assert vẫn đạt" {
  spec approved 1
  junit a.xml "$(tc 'AC1: a' "$ASSERT")$(tc 'AC1: b')"
  report "$T/a.xml"
  ok
}

@test "done: AC không có test thì không đạt" {
  spec done 1 2
  report "$F/vitest-pass.xml"
  rejected '^AC2: không có test'
}

@test "done: assert, error, skip đều không đạt" {
  spec done 1 2
  for f in vitest-assert pytest-typeerror pytest-skip; do
    report "$F/$f.xml"
    rejected '^AC1: '
  done
}

@test "approved: test không có mã AC không đạt" {
  spec approved 1
  junit a.xml "$(tc 'AC1: a' "$ASSERT")$(tc 'cộng hai số' "$ASSERT")"
  report "$T/a.xml"
  rejected 'không gắn AC.*cộng hai số'
}

@test "approved: mã AC không có trong SPEC không đạt" {
  spec approved 1
  junit a.xml "$(tc 'AC1: a' "$ASSERT")$(tc 'AC7: b' "$ASSERT")"
  report "$T/a.xml"
  rejected '^AC7: .*không có trong SPEC'
}

@test "AC10 không được tính là AC1" {
  spec approved 1 10
  junit a.xml "$(tc 'AC10: a' "$ASSERT")"
  report "$T/a.xml"
  rejected '^AC1: không có test'
  lacks 'AC10: không'
}

@test "test_ac10_ không được tính là test_ac1_" {
  spec done 1 10
  junit a.xml "$(tc test_ac10_x)"
  report "$T/a.xml"
  rejected '^AC1: không có test'
  lacks 'AC10: không'
}

@test "nhiều file XML cho một SPEC được gộp" {
  spec done 1 2
  junit a.xml "$(tc 'AC1: a')"
  junit b.xml "$(tc 'test_ac2_b[1-2]')"
  report "$T/a.xml" "$T/b.xml"
  ok
}

@test "một trong nhiều file không có test thì không đạt" {
  spec done 1
  junit a.xml "$(tc 'AC1: a')"
  report "$T/a.xml" "$F/pytest-empty.xml"
  rejected 'không có test nào'
}

@test "XML hỏng, rỗng, thiếu, không phải JUnit" {
  spec done 1
  printf '<testsuites><testsuite>' > "$T/bad.xml"
  : > "$T/empty.xml"
  printf '<html/>' > "$T/html.xml"
  for f in bad empty missing html; do
    report "$T/$f.xml"
    rejected "$f.xml"
    lacks Traceback
  done
}

@test "<error> nằm ngoài testcase không bị bỏ qua" {
  spec done 1
  junit a.xml "$(tc 'AC1: a')<error message=\"x\"/>"
  report "$T/a.xml"
  rejected 'ngoài testcase'
}

# ── SPEC ──
@test "status lạ hoặc thiếu" {
  spec draft 1
  report "$F/vitest-pass.xml"
  rejected 'status'
  printf '# không front-matter\nstatus: done\n' > "$T/spec.md"
  report "$F/vitest-pass.xml"
  rejected 'status'
}

@test "SPEC không có AC nào" {
  spec done
  report "$F/vitest-pass.xml"
  rejected 'không có AC'
}

@test "AC trùng" {
  spec done 1 1
  report "$F/vitest-pass.xml"
  rejected '^AC1: .*trùng'
}

@test "SPEC thiếu" {
  report "$F/vitest-pass.xml"
  rejected 'spec.md'
  lacks Traceback
}

# ── XML không tin cậy ──
@test "từ chối DOCTYPE và ENTITY, kể cả UTF-16" {
  spec done 1
  printf '<?xml version="1.0"?><!DOCTYPE t [<!ENTITY a "AC1">]><testsuites><testsuite><testcase name="&a;: x"/></testsuite></testsuites>' > "$T/a.xml"
  report "$T/a.xml"
  rejected 'DOCTYPE'
  printf '<?xml version="1.0"?><!DOCTYPE testsuites><testsuites/>' > "$T/b.xml"
  report "$T/b.xml"
  rejected 'DOCTYPE'
  python3 -c 'import sys; open(sys.argv[1],"wb").write(open(sys.argv[2]).read().replace("?>", " encoding=\"utf-16\"?>",1).encode("utf-16"))' "$T/c.xml" "$T/a.xml"
  report "$T/c.xml"
  rejected 'DOCTYPE'
}

@test "tên test không chèn được lệnh GitHub Actions hay ký tự điều khiển" {
  spec approved 1
  junit a.xml "$(tc '::error::a&#10;::add-mask::b&#13;##[warning]c&#x9b;31m&#x2028;::d' "$ASSERT")"
  report "$T/a.xml"
  rejected 'không gắn AC'
  [ "$(grep -c . <<<"$output")" -eq 2 ]
  lacks '::'
  lacks '##['
  lacks $'\xc2\x9b'
  lacks $'\r'
  lacks $'\xe2\x80\xa8'
}

@test "giá trị status không chèn được lệnh" {
  spec '::stop-commands::x' 1
  report "$F/vitest-pass.xml"
  rejected 'status'
  lacks '::'
}

@test "in được tiếng Việt khi locale C" {
  spec done 1
  LC_ALL=C PYTHONUTF8=0 PYTHONCOERCECLOCALE=0 run python3 "$SCRIPT" "$T/spec.md" "$F/vitest-assert.xml"
  rejected '^AC1: '
  lacks Traceback
}

@test "sai tham số thoát 2" {
  run python3 "$SCRIPT"
  [ "$status" -eq 2 ]
  run python3 "$SCRIPT" only-spec.md
  [ "$status" -eq 2 ]
}

# ── dòng gần giống AC trong mục Acceptance criteria ──

@test "dòng có checkbox hoặc bắt đầu bằng AC mà sai mẫu: báo số dòng" {
  local line
  for line in '  - [ ] **AC7**: thụt đầu dòng' '* [ ] **AC8**: dấu sao' '- [ ] AC9: không đậm' \
    '- **AC2**: không có checkbox' 'AC2: chữ thường' '**AC2** đậm' '### AC2' '1. [x] AC2' '- [ ] việc khác' \
    '-  [ ] **AC2**: thừa dấu cách' '- [] **AC2**: thiếu dấu cách' '- [ ] **ac2**: chữ thường' '> - [ ] **AC2**: trích' \
    '- [ ] ** AC2**: lệch'; do
    printf -- '---\nstatus: approved\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: a\n%s\n\n## Khác\n' "$line" > "$T/spec.md"
    junit a.xml "$(tc 'AC1: a' "$ASSERT")"
    report "$T/a.xml"
    rejected '^SPEC dòng 8: ' || { echo "lọt: $line / $output"; return 1; }
  done
}

@test "văn xuôi, liên kết, dòng nối và mục khác không bị coi là AC sai mẫu" {
  printf -- '---\nstatus: approved\n---\n## Failure and edge cases\n- [ ]\n- [ ] (AC1)\nAC1 ở mục khác\n\n## Acceptance criteria\nMỗi tiêu chí như AC1 cần test.\n\n- [ ] **AC1**: a\n  Then xong, xem AC1.\n- [x](http://x)\n- ghi chú [x]\n- ACID không phải AC\n\n## AC → test\n| AC1 | AC1: a |\n- [ ] khác\n' > "$T/spec.md"
  junit a.xml "$(tc 'AC1: a' "$ASSERT")"
  report "$T/a.xml"
  ok
}

@test "dòng sai mẫu trong SPEC không chèn được lệnh Actions" {
  printf -- '---\nstatus: approved\n---\n## Acceptance criteria\n- [ ] **AC1**: a\n- [ ] ::error::x\n' > "$T/spec.md"
  junit a.xml "$(tc 'AC1: a' "$ASSERT")"
  report "$T/a.xml"
  rejected '^SPEC dòng 6: '
  lacks '::error::'
}

@test "SPEC là '-' thì đọc từ stdin" {
  spec approved 1
  junit a.xml "$(tc 'AC1: a' "$ASSERT")"
  run bash -c 'python3 "$1" - "$2" < "$3"' _ "$SCRIPT" "$T/a.xml" "$T/spec.md"
  ok
}

@test "mẫu SPEC trong bootstrap và py-sample không có dòng sai mẫu" {
  local f
  for f in "$BATS_TEST_DIRNAME"/../../bootstrap/product/spec/_TEMPLATE.md "$BATS_TEST_DIRNAME"/../fixtures/py-sample/spec/*.md; do
    cp "$f" "$T/spec.md"
    junit a.xml "$(tc 'AC1: a' "$ASSERT")"
    report "$T/a.xml"
    lacks 'SPEC dòng'
  done
}

# ── so file trên đĩa với báo cáo ──

# tcc <classname> <tên test> [thân]
tcc() { printf '<testcase classname="%s" name="%s">%s</testcase>' "$1" "$2" "${3:-}"; }

@test "đủ file thì đạt, kể cả pytest có class" {
  spec done 1
  junit v.xml "$(tcc a/1/x.test.ts 'AC1: t')$(tcc a/1/y.test.ts 'AC1: t')"
  report --vitest "$T/v.xml" $'a/1/x.test.ts\na/1/y.test.ts'
  ok
  junit p.xml "$(tcc a.1.test_a test_ac1_t)$(tcc a.1.con.test_b.TestB test_ac1_u)"
  report --pytest "$T/p.xml" $'a/1/test_a.py\na/1/con/test_b.py'
  ok
  report --vitest "$T/v.xml" $'a/1/x.test.ts\na/1/y.test.ts' --pytest "$T/p.xml" $'a/1/test_a.py\na/1/con/test_b.py'
  ok
}

@test "file không có trong báo cáo: trượt" {
  spec done 1
  junit v.xml "$(tcc a/1/x.test.ts 'AC1: t')"
  report --vitest "$T/v.xml" $'a/1/x.test.ts\na/1/y.test.ts'
  rejected '^không được chạy hoặc không có test: a/1/y\.test\.ts$'
  junit p.xml "$(tcc a.1.test_ab test_ac1_t)"
  report --pytest "$T/p.xml" $'a/1/test_a.py\na/1/test_ab.py'
  rejected '^không được chạy hoặc không có test: a/1/test_a\.py$'
  lacks 'test_ab'
}

@test "test của file lạ hoặc thiếu classname: trượt" {
  spec done 1
  junit v.xml "$(tcc a/1/x.test.ts 'AC1: t')$(tcc e2e-a/1/x.test.ts 'AC1: t')$(tcc '' 'AC1: t')"
  report --vitest "$T/v.xml" a/1/x.test.ts
  rejected '^test không thuộc file nào của id này: e2e-a/1/x\.test\.ts$'
  rejected '^test không thuộc file nào của id này: AC1: t$'
}

@test "classname khớp nhiều file: trượt, không đoán" {
  spec done 1
  junit p.xml "$(tcc a.1.b.c.test_x test_ac1_t)"
  report --pytest "$T/p.xml" $'a/1/b.c/test_x.py\na/1/b/c/test_x.py'
  rejected '^classname khớp nhiều file: a\.1\.b\.c\.test_x$'
  junit p.xml "$(tcc a.1.test_a test_ac1_t)$(tcc a.1.test_a.test_b test_ac1_t)"
  report --pytest "$T/p.xml" $'a/1/test_a.py\na/1/test_a/test_b.py'
  rejected '^classname khớp nhiều file: a\.1\.test_a\.test_b$'
}

@test "import hỏng của pytest không có classname: vẫn nhận ra file" {
  spec approved 1
  report --pytest "$F/pytest-import.xml" t/test_import.py
  rejected '\(error\) không được phép'
  lacks 'không được chạy'
  lacks 'không thuộc file nào'
}

@test "thiếu giá trị sau --vitest, --pytest: thoát 2" {
  spec done 1
  report --vitest "$T/v.xml"
  [ "$status" -eq 2 ]
}
