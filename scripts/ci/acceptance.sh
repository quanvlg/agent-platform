#!/usr/bin/env bash
# Chạy test chấp nhận trong tests/acceptance/<id>/ theo trạng thái của spec/<id>.md.
#
# Front-matter của SPEC phải có dòng `status:` với một trong các giá trị:
#   approved  SPEC đã duyệt, chưa có code   -> test PHẢI đỏ (chặn test tự xác nhận)
#   done      Đã cài đặt                     -> test PHẢI xanh
#
# Chạy từ gốc repo sản phẩm. Thoát 0 khi mọi id đúng kỳ vọng.
set -euo pipefail

ACCEPT_DIR="${ACCEPT_DIR:-tests/acceptance}"
SPEC_DIR="${SPEC_DIR:-spec}"
# Cho phép thay lệnh chạy test khi tự kiểm script (bats).
VITEST_CMD="${VITEST_CMD:-npx --no -- vitest run}"
PYTEST_CMD="${PYTEST_CMD:-uv run --frozen pytest -q}"

spec_status() {
  # In giá trị `status:` trong khối front-matter đầu file (giữa hai dòng ---).
  awk '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    NR > 1 && $1 == "status:" { print $2; exit }
  ' "$1"
}


if [[ ! -d "$ACCEPT_DIR" ]]; then
  echo "Không có $ACCEPT_DIR, bỏ qua."
  exit 0
fi

failures=()
shopt -s nullglob

for dir in "$ACCEPT_DIR"/*/; do
  dir="${dir%/}"
  id="$(basename "$dir")"
  spec="$SPEC_DIR/$id.md"

  if [[ ! -f "$spec" ]]; then
    failures+=("$id: thiếu $spec")
    continue
  fi

  status="$(spec_status "$spec")"
  case "$status" in
    approved|done) ;;
    *)
      failures+=("$id: status không hợp lệ '${status}' trong $spec (cần approved|done)")
      continue
      ;;
  esac

  # find thay cho globstar để chạy được cả trên bash 3.2 (macOS).
  n_ts=$(find "$dir" -type f -name '*.test.ts' | wc -l)
  n_py=$(find "$dir" -type f -name 'test_*.py' | wc -l)
  if (( n_ts == 0 && n_py == 0 )); then
    failures+=("$id: không có file test nào trong $dir")
    continue
  fi

  echo "::group::$id ($status)"
  all_green=true
  bad_error=false

  if (( n_ts > 0 )); then
    rc=0
    # shellcheck disable=SC2086  # cố ý tách lệnh thành từ
    $VITEST_CMD "$dir" || rc=$?
    echo "vitest $dir -> $rc"
    [[ "$rc" == 0 ]] || all_green=false
  fi

  if (( n_py > 0 )); then
    rc=0
    # shellcheck disable=SC2086
    $PYTEST_CMD "$dir" || rc=$?
    echo "pytest $dir -> $rc"
    # pytest: 1 = có test hỏng; >1 = lỗi thu thập/cấu hình -> không tính là "đỏ hợp lệ".
    case "$rc" in
      0) ;;
      1) all_green=false ;;
      *) all_green=false; bad_error=true ;;
    esac
  fi
  echo "::endgroup::"

  if [[ "$status" == "done" && "$all_green" != true ]]; then
    failures+=("$id: SPEC đã done nhưng test chấp nhận đỏ")
  elif [[ "$status" == "approved" && "$all_green" == true ]]; then
    failures+=("$id: SPEC chưa cài đặt nhưng test chấp nhận đã xanh (test không kiểm được gì)")
  elif [[ "$status" == "approved" && "$bad_error" == true ]]; then
    failures+=("$id: test chấp nhận lỗi thu thập/cấu hình, không phải đỏ do chưa có code")
  fi
done

if (( ${#failures[@]} > 0 )); then
  for f in "${failures[@]}"; do echo "::error::$f" >&2; done
  exit 1
fi
echo "Test chấp nhận: mọi id đúng kỳ vọng."
