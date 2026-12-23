#!/usr/bin/env bash
# Runner giả cho test. Đọc trong fake/<id>/ của thư mục đang chạy, <id> là tên thư mục test được truyền vào:
# rc (mã thoát, mặc định 0), ts.xml hoặc py.xml (báo cáo cho sẵn), noxml (không tạo báo cáo), out (in ra stdout).
# Không có báo cáo cho sẵn thì mỗi file test một testcase, classname như công cụ thật, kết quả theo rc:
# 0 = AC1 pass, 1 = AC1 đỏ kiểu assert, khác = lỗi thu thập.
[[ -n "${ARGS_LOG:-}" ]] && printf "%s\n" "$*" >>"$ARGS_LOG"
dir="" out="" kind=py pattern='test_*.py'
for arg in "$@"; do
  case "$arg" in
    --outputFile=*) out=${arg#*=}; kind=ts pattern='*.test.ts' ;;
    --junitxml=*) out=${arg#*=} ;;
    -*) ;;
    *) dir=$arg ;;
  esac
done
dir=${dir%/}
fake="fake/${dir##*/}"
rc=$(cat "$fake/rc" 2>/dev/null || echo 0)
[[ -f "$fake/out" ]] && cat "$fake/out"
if [[ -n "$out" && ! -f "$fake/noxml" ]]; then
  if [[ -f "$fake/$kind.xml" ]]; then
    cp "$fake/$kind.xml" "$out"
  else
    case "$rc" in
      0) body="" ;;
      1) body='<failure message="x" type="AssertionError"/>' ;;
      *) body='<error message="collection failure"/>' ;;
    esac
    {
      printf '<testsuites><testsuite>'
      find "$dir" -type f -name "$pattern" | while IFS= read -r f; do
        if [[ "$kind" == py ]]; then f=${f%.py}; f=${f//\//.}; fi
        printf '<testcase classname="%s" name="AC1: t">%s</testcase>' "$f" "$body"
      done
      printf '</testsuite></testsuites>'
    } >"$out"
  fi
fi
exit "$rc"
