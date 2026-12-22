#!/usr/bin/env bats
# Chạy đúng đoạn `run:` của job ci-gate trong product-ci.yml với kết quả job giả.

setup() {
  awk '/^  ci-gate:/ {job=1} job && body {sub(/^ {10}/, ""); print} job && /^        run: \|$/ {body=1}' \
    "$BATS_TEST_DIRNAME/../../.github/workflows/product-ci.yml" > "$BATS_TEST_TMPDIR/gate.sh"
  grep -q 'RESULTS' "$BATS_TEST_TMPDIR/gate.sh"
}

# gate <sự kiện> <kết quả coverage> <kết quả ts> [TS_PRESENT]
gate() {
  RESULTS="$(jq -n --arg c "$2" --arg t "$3" '{ts:{result:$t}, py:{result:"success"},
    acceptance:{result:"success"}, coverage:{result:$c}, zizmor:{result:"success"}}')" \
    GITHUB_EVENT_NAME="$1" TS_PRESENT="${4:-true}" PY_PRESENT=false \
    run bash "$BATS_TEST_TMPDIR/gate.sh"
}

@test "mọi job xanh thì cổng xanh" {
  gate pull_request success success
  [ "$status" -eq 0 ]
}

@test "coverage skipped chỉ được phép khi không phải PR" {
  gate push skipped success
  [ "$status" -eq 0 ]
  gate pull_request skipped success
  [ "$status" -eq 1 ]
  grep -q '::error::Job không đạt: coverage' <<<"$output"
}

@test "một job đỏ, bị huỷ hoặc bị bỏ qua thì cổng đỏ" {
  for r in failure cancelled skipped; do
    gate push success "$r"
    [ "$status" -eq 1 ]
    grep -q '::error::Job không đạt: ts' <<<"$output"
  done
  gate push failure success
  [ "$status" -eq 1 ]
}

@test "không có TypeScript lẫn Python thì cổng đỏ" {
  gate pull_request success success false
  [ "$status" -eq 1 ]
  grep -q 'Không thấy package.json' <<<"$output"
}

@test "nhiều job không đạt được nêu trên một dòng ::error::" {
  gate pull_request failure failure
  [ "$status" -eq 1 ]
  grep -qx '::error::Job không đạt: ts, coverage' <<<"$output"
}

@test "ci-gate của platform: nêu mọi job không đạt trên một dòng ::error::" {
  awk '/^  ci-gate:/ {job=1} job && body {sub(/^ {10}/, ""); print} job && /^        run: \|$/ {body=1}' \
    "$BATS_TEST_DIRNAME/../../.github/workflows/ci.yml" > "$BATS_TEST_TMPDIR/platform.sh"
  RESULTS='{"docs":{"result":"failure"},"quality":{"result":"success"},"zizmor":{"result":"skipped"}}' \
    run bash "$BATS_TEST_TMPDIR/platform.sh"
  [ "$status" -eq 1 ]
  grep -qx '::error::Job không đạt: docs, zizmor' <<<"$output"
  RESULTS='{"docs":{"result":"success"}}' run bash "$BATS_TEST_TMPDIR/platform.sh"
  [ "$status" -eq 0 ]
}
