#!/usr/bin/env bash
# Chạy test chấp nhận trong tests/acceptance/<id>/ theo trạng thái của spec/<id>.md.
# Đạt hay không do acceptance_report.py quyết định từ báo cáo JUnit (CONTRACTS §3),
# không dựa vào mã thoát của công cụ test.
#
# Front-matter của SPEC phải có dòng `status:` với một trong các giá trị:
#   approved  SPEC đã duyệt, chưa có code   -> test PHẢI đỏ (chặn test tự xác nhận)
#   done      Đã cài đặt                     -> test PHẢI xanh
#
# Chạy từ gốc repo sản phẩm. Thoát 0 khi mọi id đúng kỳ vọng.
#
# Test do AI viết, chạy cùng user với script này nên sửa được file trên đĩa. Vì vậy bộ chấm, mọi SPEC
# và chính script này được nạp hết vào bộ nhớ trước khi test đầu tiên chạy.
# Giới hạn còn lại: báo cáo JUnit do tiến trình test ghi, nên test cố ý vẫn giả được báo cáo.
# Người duyệt phải đọc file test.
set -euo pipefail

ACCEPT_DIR="${ACCEPT_DIR:-tests/acceptance}"
SPEC_DIR="${SPEC_DIR:-spec}"
# Cho phép thay lệnh chạy test khi tự kiểm script (bats).
VITEST_CMD="${VITEST_CMD:-npx --no -- vitest run}"
PYTEST_CMD="${PYTEST_CMD:-uv run --frozen pytest -q}"
grader="$(<"$(dirname "${BASH_SOURCE[0]}")/acceptance_report.py")"
# File rỗng chạy bằng python -c sẽ thoát 0.
[[ -n "$grader" ]] || { echo "::error::Không đọc được acceptance_report.py" >&2; exit 1; }
# Đường dẫn đầy đủ, để test không chèn được python3 khác vào PATH.
python="$(command -v python3)"

# grade <nội dung SPEC> <junit.xml...>: chấm bằng bản trong bộ nhớ. -S: không nạp site-packages.
grade() {
  local text="$1"
  shift
  printf '%s\n' "$text" | "$python" -I -S -c "$grader" - "$@"
}

spec_status() {
  # In giá trị `status:` trong khối front-matter đầu SPEC (giữa hai dòng ---).
  awk '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    NR > 1 && $1 == "status:" { print $2; exit }
  ' <<<"$1"
}

# vitest_has_error <nội dung SPEC> <junit.xml>: chỉ để chọn câu tóm tắt, không quyết định đạt hay không.
vitest_has_error() {
  local reasons
  reasons="$(grade "$1" "$2" 2>&1 || true)"
  grep -q '(error) không được phép khi approved$' <<<"$reasons"
}

shopt -s nullglob
failures=()
ids=""

# add_id <tên>: tên lấy từ file trong repo nên không tin cậy, chỉ nhận số.
add_id() {
  if [[ "$1" =~ ^[0-9]+$ ]]; then
    ids+="$1"$'\n'
  else
    failures+=("tên không hợp lệ '$(printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9._-' '?')' (id phải là số)")
  fi
}

for f in "$SPEC_DIR"/*.md; do
  name="$(basename "$f" .md)"
  [[ "$name" == _TEMPLATE ]] || add_id "$name"
done
for d in "$ACCEPT_DIR"/*/; do
  add_id "$(basename "$d")"
done
ids="$(printf '%s' "$ids" | sort -un)"

tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT
# Output của test là dữ liệu không tin cậy: tắt lệnh workflow trong lúc chạy nó.
token="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"

# run_tool <lệnh...>: đặt $rc.
run_tool() {
  echo "::stop-commands::$token"
  rc=0
  "$@" 2>&1 || rc=$?
  # Xuống dòng trước để output thiếu newline không nuốt mất lệnh mở lại.
  printf '\n::%s::\n' "$token"
}

# Vòng một: đọc mọi thứ cần từ đĩa. Test của id trước không đổi được SPEC của id sau.
run_ids=() texts=() statuses=() ts_counts=() py_counts=()
for id in $ids; do
  dir="$ACCEPT_DIR/$id"
  spec="$SPEC_DIR/$id.md"

  if [[ ! -f "$spec" ]]; then
    failures+=("$id: thiếu $spec")
    continue
  fi

  text="$(<"$spec")"
  status="$(spec_status "$text")"
  case "$status" in
    approved|done) ;;
    *)
      failures+=("$id: status không hợp lệ '${status}' trong $spec (cần approved|done)")
      continue
      ;;
  esac

  # find thay cho globstar để chạy được cả trên bash 3.2 (macOS).
  n_ts=0 n_py=0
  if [[ -d "$dir" ]]; then
    n_ts=$(find "$dir" -type f -name '*.test.ts' | wc -l)
    n_py=$(find "$dir" -type f -name 'test_*.py' | wc -l)
  fi
  if (( n_ts == 0 && n_py == 0 )); then
    failures+=("$id: không có file test nào trong $dir")
    continue
  fi

  run_ids+=("$id") texts+=("$text") statuses+=("$status") ts_counts+=("$n_ts") py_counts+=("$n_py")
done

# Vòng hai nằm trọn trong một hàm và thoát ngay trên dòng gọi: Bash đọc script dần theo dòng, nên phần
# nào chưa đọc thì test ghi đè được.
main() {
  local i
  for ((i = 0; i < ${#run_ids[@]}; i++)); do
    id="${run_ids[i]}" text="${texts[i]}" status="${statuses[i]}" n_ts="${ts_counts[i]}" n_py="${py_counts[i]}"
    dir="$ACCEPT_DIR/$id"

    echo "::group::$id ($status)"
    reports=()
    all_green=true
    bad_error=false
    missing=false

    if (( n_ts > 0 )); then
      out="$tmp/$id-vitest.xml"
      # Vitest lọc theo chuỗi con: dấu / cuối để 1 không khớp 10, --exclude để
      # không chạy thư mục tests/acceptance lồng ở nơi khác (vd. apps/x/).
      # shellcheck disable=SC2086  # cố ý tách lệnh thành từ
      run_tool $VITEST_CMD "--exclude=**/*/$ACCEPT_DIR/**" "$dir/" --reporter=default --reporter=junit "--outputFile=$out"
      echo "vitest $dir -> $rc"
      [[ "$rc" == 0 ]] || all_green=false
      if [[ -s "$out" ]]; then
        reports+=("$out")
      else
        missing=true
        failures+=("$id: vitest không tạo báo cáo")
      fi
    fi

    if (( n_py > 0 )); then
      out="$tmp/$id-pytest.xml"
      # shellcheck disable=SC2086
      run_tool $PYTEST_CMD --continue-on-collection-errors "$dir" "--junitxml=$out"
      echo "pytest $dir -> $rc"
      case "$rc" in
        0) ;;
        1) all_green=false ;;
        *) all_green=false; bad_error=true ;;
      esac
      if [[ -s "$out" ]]; then
        reports+=("$out")
      else
        missing=true
        failures+=("$id: pytest không tạo báo cáo")
      fi
    fi
    echo "::endgroup::"

    report_rc=0
    if (( ${#reports[@]} > 0 )); then
      grade "$text" "${reports[@]}" 2>"$tmp/reasons" || report_rc=$?
      sed "s/^/$id: /" "$tmp/reasons" >&2
    fi

    # Mã thoát của công cụ chỉ dùng để gợi ý lý do, không quyết định đạt hay không.
    if (( report_rc != 0 )); then
      if [[ "$status" == "done" ]]; then
        failures+=("$id: SPEC đã done nhưng test chấp nhận không đạt")
      elif [[ "$all_green" == true && "$missing" == false ]]; then
        failures+=("$id: SPEC chưa cài đặt nhưng test chấp nhận đã xanh (test không kiểm được gì)")
      elif [[ "$bad_error" == true ]]; then
        failures+=("$id: test chấp nhận lỗi thu thập/cấu hình, không phải đỏ do chưa có code")
      elif (( n_ts > 0 )) && vitest_has_error "$text" "$tmp/$id-vitest.xml"; then
        failures+=("$id: test chấp nhận lỗi import hoặc cấu hình (hoặc exception khác), không phải đỏ do assertion")
      else
        failures+=("$id: test chấp nhận chưa đỏ đúng cách")
      fi
    fi
  done

  if (( ${#failures[@]} > 0 )); then
    for f in "${failures[@]}"; do echo "::error::$f" >&2; done
    exit 1
  fi
  echo "Test chấp nhận: mọi id đúng kỳ vọng."
}
main; exit
