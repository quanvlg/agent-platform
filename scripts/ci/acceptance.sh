#!/usr/bin/env bash
# Chạy test chấp nhận trong tests/acceptance/<id>/ theo trạng thái của spec/<id>.md.
# Đạt hay không do acceptance_report.py quyết định từ báo cáo JUnit (CONTRACTS §3),
# mã thoát của công cụ test không đủ để đạt. Riêng pytest: mã thoát trái với báo cáo thì trượt.
#
# Front-matter của SPEC phải có đúng một dòng `status: <giá trị>`, sau đó có thể có chú thích:
#   approved  SPEC đã duyệt, chưa có code   -> test PHẢI đỏ (chặn test tự xác nhận)
#   done      Đã cài đặt                     -> test PHẢI xanh
#
# Chạy từ gốc repo sản phẩm. Thoát 0 khi mọi id đúng kỳ vọng.
#
# Trong tests/acceptance chỉ được có <id>/**/*.test.ts và <id>/**/test_*.py, và mọi file đó phải có mặt
# trong báo cáo. Nếu không, một test đỏ mà công cụ bỏ qua sẽ không ai thấy.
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

# grade <nội dung SPEC> <báo cáo...>: chấm bằng bản trong bộ nhớ. -S: không nạp site-packages.
grade() {
  local text="$1"
  shift
  printf '%s\n' "$text" | "$python" -I -S -c "$grader" - "$@"
}

spec_status() {
  # In giá trị `status:` trong khối front-matter đầu SPEC (giữa hai dòng ---). Nhiều dòng status hoặc
  # sai dạng thì in rỗng: acceptance_report.py tách từ khác awk nên có thể đọc ra giá trị khác.
  awk '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    /status:/ { n++; value = /^status: [a-z]+( |$)/ ? $2 : "" }
    END { if (n == 1) print value }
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

# printable <chuỗi>: tên lấy từ file trong repo nên không tin cậy.
printable() { printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9._/-' '?'; }

# add_id <tên>: chỉ nhận số, không có 0 ở đầu (01 và 1 là hai thư mục khác nhau).
add_id() {
  if [[ "$1" =~ ^[1-9][0-9]*$ ]]; then
    ids+="$1"$'\n'
  else
    failures+=("tên không hợp lệ '$(printable "$1")' (id phải là số, không có 0 ở đầu)")
  fi
}

tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT

# SPEC nằm chỗ khác, hoặc tên ẩn, thì vòng lặp bên dưới không thấy.
if [[ -d "$SPEC_DIR" ]]; then
  find -H "$SPEC_DIR" -mindepth 1 ! -type d -iname '*.md' -print0 >"$tmp/specs"
  while IFS= read -r -d '' f; do
    [[ "$f" =~ ^"$SPEC_DIR"/[^./][^/]*\.md$ && "$f" != *[[:cntrl:]]* ]] ||
      failures+=("$(printable "$f"): SPEC phải là $SPEC_DIR/<id>.md")
  done <"$tmp/specs"
fi

# Mọi file trong ACCEPT_DIR: là test hợp lệ thì vào ts_files hoặc py_files, còn lại là lỗi.
ts_files="" py_files=""
if [[ -L "$ACCEPT_DIR" || ( -e "$ACCEPT_DIR" && ! -d "$ACCEPT_DIR" ) ]]; then
  failures+=("$ACCEPT_DIR phải là thư mục thật")
elif [[ -d "$ACCEPT_DIR" ]]; then
  find "$ACCEPT_DIR" -mindepth 1 ! -type d -print0 >"$tmp/files"
  while IFS= read -r -d '' f; do
    rel="${f#"$ACCEPT_DIR"/}"
    if [[ ! -L "$f" && ( "$rel" == .gitkeep || "$rel" == */__pycache__/*.pyc ) ]]; then
      continue
    elif [[ -f "$f" && ! -L "$f" && "$rel" =~ ^[1-9][0-9]*/ && "/$rel" != */.* && "$rel" != *[[:cntrl:]]* ]]; then
      case "${rel##*/}" in
        *.test.ts) ts_files+="$f"$'\n'; continue ;;
        test_*.py) py_files+="$f"$'\n'; continue ;;
      esac
    fi
    failures+=("$(printable "$f"): chỉ nhận <id>/**/*.test.ts và <id>/**/test_*.py, không ẩn, không symlink. Helper, conftest.py, dữ liệu thử đặt ngoài $ACCEPT_DIR")
  done <"$tmp/files"
fi

# files_of <id> <danh sách>: các file của id đó, mỗi dòng một file.
files_of() {
  local f
  while IFS= read -r f; do
    [[ "$f" != "$ACCEPT_DIR/$1/"* ]] || printf '%s\n' "$f"
  done <<<"$2"
}

for f in "$SPEC_DIR"/*.md; do
  name="$(basename "$f" .md)"
  [[ "$name" == _TEMPLATE ]] || add_id "$name"
done
for d in "$ACCEPT_DIR"/*/; do
  add_id "$(basename "$d")"
done
ids="$(printf '%s' "$ids" | sort -un)"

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

# Vòng một: đọc mọi thứ cần từ đĩa. Test của id trước không đổi được SPEC hay danh sách file của id sau.
run_ids=() texts=() statuses=() ts_lists=() py_lists=()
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
      failures+=("$id: status không hợp lệ '$(printable "$status")' trong $spec (cần đúng một dòng 'status: approved' hoặc 'status: done')")
      continue
      ;;
  esac

  ts="$(files_of "$id" "$ts_files")" py="$(files_of "$id" "$py_files")"
  if [[ -z "$ts$py" ]]; then
    failures+=("$id: không có file test nào trong $dir")
    continue
  fi

  run_ids+=("$id") texts+=("$text") statuses+=("$status") ts_lists+=("$ts") py_lists+=("$py")
done

# Vòng hai nằm trọn trong một hàm và thoát ngay trên dòng gọi: Bash đọc script dần theo dòng, nên phần
# nào chưa đọc thì test ghi đè được.
main() {
  local i
  for ((i = 0; i < ${#run_ids[@]}; i++)); do
    id="${run_ids[i]}" text="${texts[i]}" status="${statuses[i]}" ts="${ts_lists[i]}" py="${py_lists[i]}"
    dir="$ACCEPT_DIR/$id"

    echo "::group::$id ($status)"
    reports=()
    all_green=true
    bad_error=false
    missing=false
    py_odd=""   # mã thoát của pytest khi nó trái với một báo cáo đạt

    if [[ -n "$ts" ]]; then
      out="$tmp/$id-vitest.xml"
      # Vitest lọc theo chuỗi con: dấu / cuối để 1 không khớp 10, --exclude để
      # không chạy thư mục tests/acceptance lồng ở nơi khác (vd. apps/x/, e2e-tests/acceptance/).
      # --bail=0 thắng bail trong cấu hình repo: test bị bail bỏ qua được ghi trong báo cáo như test pass.
      # shellcheck disable=SC2086  # cố ý tách lệnh thành từ
      run_tool $VITEST_CMD --bail=0 "--exclude=**/?*$ACCEPT_DIR/**" "--exclude=**/*/$ACCEPT_DIR/**" \
        "$dir/" --reporter=default --reporter=junit "--outputFile=$out"
      echo "vitest $dir -> $rc"
      [[ "$rc" == 0 ]] || all_green=false
      if [[ -s "$out" ]]; then
        reports+=(--vitest "$out" "$ts")
      else
        missing=true
        failures+=("$id: vitest không tạo báo cáo")
      fi
    fi

    if [[ -n "$py" ]]; then
      out="$tmp/$id-pytest.xml"
      # --maxfail=0 thắng -x hay --maxfail trong addopts, để mọi test đều chạy.
      # shellcheck disable=SC2086
      run_tool $PYTEST_CMD --continue-on-collection-errors --maxfail=0 "$dir" "--junitxml=$out"
      echo "pytest $dir -> $rc"
      # done cần 0. approved cần 1, trừ khi có Vitest: lúc đó các test đỏ có thể đều ở bên Vitest.
      case "$rc" in
        0) [[ "$status" == "done" || -n "$ts" ]] || py_odd=0 ;;
        1) all_green=false; [[ "$status" != "done" ]] || py_odd=1 ;;
        *)
          # Vd. pytest.exit(), Ctrl-C: các test chưa chạy không có trong báo cáo.
          all_green=false; bad_error=true
          failures+=("$id: pytest thoát mã $rc, dừng giữa chừng hoặc lỗi cấu hình")
          ;;
      esac
      if [[ -s "$out" ]]; then
        reports+=(--pytest "$out" "$py")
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

    # Báo cáo đã không đạt thì mã thoát chỉ dùng để gợi ý lý do.
    if (( report_rc != 0 )); then
      if [[ "$status" == "done" ]]; then
        failures+=("$id: SPEC đã done nhưng test chấp nhận không đạt")
      elif [[ "$all_green" == true && "$missing" == false ]]; then
        failures+=("$id: SPEC chưa cài đặt nhưng test chấp nhận đã xanh (test không kiểm được gì)")
      elif [[ "$bad_error" == true ]]; then
        failures+=("$id: test chấp nhận lỗi thu thập/cấu hình, không phải đỏ do chưa có code")
      elif [[ -n "$ts" ]] && vitest_has_error "$text" "$tmp/$id-vitest.xml"; then
        failures+=("$id: test chấp nhận lỗi import hoặc cấu hình (hoặc exception khác), không phải đỏ do assertion")
      else
        failures+=("$id: test chấp nhận chưa đỏ đúng cách")
      fi
    elif [[ -n "$py_odd" ]]; then
      # Vd. session.shouldfail, pytest.exit(returncode=...): test chưa chạy không có trong báo cáo.
      failures+=("$id: pytest thoát mã $py_odd nhưng báo cáo thì đạt: có test chưa chạy, hoặc plugin đổi mã thoát")
    fi
  done

  if (( ${#failures[@]} > 0 )); then
    for f in "${failures[@]}"; do echo "::error::$f" >&2; done
    exit 1
  fi
  echo "Test chấp nhận: mọi id đúng kỳ vọng."
}
main; exit
