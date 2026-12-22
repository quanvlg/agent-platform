#!/usr/bin/env bash
# Runner giả cho test. Đọc trong <dir>: .rc (mã thoát, mặc định 0), .xml (báo cáo cho sẵn),
# .noxml (không tạo báo cáo), .out (in ra stdout). Không có .xml thì sinh theo .rc:
# 0 = AC1 pass, 1 = AC1 đỏ kiểu assert, khác = lỗi thu thập.
[[ -n "${ARGS_LOG:-}" ]] && printf "%s\n" "$*" >>"$ARGS_LOG"
dir="" out="" kind=py
for arg in "$@"; do
  case "$arg" in
    --outputFile=*) out=${arg#*=}; kind=ts ;;
    --junitxml=*) out=${arg#*=} ;;
    -*) ;;
    *) dir=$arg ;;
  esac
done
dir=${dir%/}
rc=$(cat "$dir/.rc" 2>/dev/null || echo 0)
[[ -f "$dir/.out" ]] && cat "$dir/.out"
if [[ -n "$out" && ! -f "$dir/.noxml" ]]; then
  if [[ -f "$dir/.$kind.xml" ]]; then
    cp "$dir/.$kind.xml" "$out"
  else
    case "$rc" in
      0) body="" ;;
      1) body='<failure message="x" type="AssertionError"/>' ;;
      *) body='<error message="collection failure"/>' ;;
    esac
    printf '<testsuites><testsuite><testcase name="AC1: t">%s</testcase></testsuite></testsuites>' "$body" >"$out"
  fi
fi
exit "$rc"
