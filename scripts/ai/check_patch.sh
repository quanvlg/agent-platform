#!/usr/bin/env bash
# Chốt chặn patch của model trước khi thành PR (docs/DESIGN_v2.md "Kiểm patch ở publish").
# Dùng: check_patch.sh <mode> <issue> <size> <patch> <repo>
#   repo là gốc một bản checkout sạch tại base_sha.
# Thoát 0 đạt | 7 patch_forbidden (mỗi lý do một dòng trên stderr) | 2 sai tham số | 1 lỗi khác.
#
# Patch là dữ liệu thù địch: không thực thi, không ghi vào repo. Danh sách thay đổi do git
# cung cấp; nội dung sau patch đọc từ index tạm và kho object tạm.
set -euo pipefail
export LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT

usage() { echo "Dùng: check_patch.sh <plan|build> <issue> <S|M> <patch> <repo>" >&2; exit 2; }

(( $# == 5 )) || usage
mode="$1" issue="$2" size="$3" patch="$4" repo="$5"
[[ "$mode" == plan || "$mode" == build ]] || usage
[[ "$issue" =~ ^[1-9][0-9]*$ ]] || usage
[[ "$size" == S || "$size" == M ]] || usage

# clean <chuỗi>: một dòng, không tạo được lệnh `::` hay `##[` của Actions.
clean() {
  local s="${1//[[:cntrl:]]/?}"
  s="${s//::/: :}"
  printf '%s' "${s//\#\#\[/## [}"
}

reasons=()
add() { reasons+=("$(clean "$1")"); }
finish() {
  if (( ${#reasons[@]} == 0 )); then
    passed=1
    exit 0
  fi
  printf 'patch_forbidden: %s\n' "${reasons[@]}" | awk '!seen[$0]++' >&2
  exit 7
}
die() { add "$1"; finish; }

tmp="$(mktemp -d)"
# Bash 3.2 có thể thoát 0 khi script chết vì set -u và có trap EXIT: chỉ finish mới được thoát 0.
passed=0
# shellcheck disable=SC2317,SC2329  # gọi qua trap; bản cũ báo SC2317
cleanup() {
  local rc=$?
  chmod -R u+w "$tmp"
  rm -r "$tmp"
  (( rc != 0 || passed )) || rc=1
  exit "$rc"
}
trap cleanup EXIT

[[ -f "$patch" ]] || die "không có file patch"
[[ -s "$patch" ]] || die "patch rỗng"
cp "$patch" "$tmp/patch" || die "không đọc được patch"

# git apply chạy trong thư mục con sẽ lặng lẽ bỏ qua file ngoài thư mục đó.
root="$(cd "$repo" 2>/dev/null && pwd -P)" || die "không mở được repo"
top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)" || die "git rev-parse lỗi"
[[ "$top" == "$root" ]] || die "repo phải là gốc của bản checkout"

# run <tên bước> <file output> <lệnh git...>: git lỗi là từ chối.
run() {
  local step="$1" out="$2" line
  shift 2
  if ! git -C "$root" "$@" >"$out" 2>"$tmp/err"; then
    while IFS= read -r line; do add "git: $line"; done <"$tmp/err"
    die "git $step lỗi, patch không áp được hoặc không đọc được"
  fi
}

apply=(apply --whitespace=nowarn)
# Chiều xuôi cho tên đích, chiều ngược cho tên nguồn của rename/copy.
run numstat "$tmp/forward" "${apply[@]}" --numstat -z "$tmp/patch"
run "numstat -R" "$tmp/reverse" "${apply[@]}" -R --numstat -z "$tmp/patch"
run summary "$tmp/summary" "${apply[@]}" --summary "$tmp/patch"

# build_forbidden <đường dẫn>: 0 khi Worker không được chạm. Không phân biệt hoa thường.
build_forbidden() {
  local p
  p="$(tr '[:upper:]' '[:lower:]' <<<"$1")"
  # Vùng cấm tính từ gốc repo. scripts/ và tools/ có thể được package.json hay cấu hình test, lint gọi
  # trong bước kiểm.
  case "$p" in
    spec | spec/* | tests/acceptance | tests/acceptance/* | ai | ai/* | scripts | scripts/* | \
      tools | tools/*) return 0 ;;
  esac
  # Thành phần ẩn (.github, .claude, .npmrc, .gitattributes...) và thư viện chép tay, ở mọi thư mục.
  case "/$p/" in
    */.* | */node_modules/*) return 0 ;;
  esac
  case "${p##*/}" in
    # Chỉ dẫn agent, chủ sở hữu
    claude.md | claude.local.md | agents.md | agents.override.md | codeowners) return 0 ;;
    # Khai báo thư viện, lockfile, script cài đặt
    package.json | package-lock.json | npm-shrinkwrap.json | yarn.lock | pnpm-lock.yaml | \
      pnpm-workspace.yaml | bun.lock | bun.lockb | binding.gyp | pyproject.toml | uv.lock | uv.toml | \
      poetry.lock | requirements*.txt | setup.py | setup.cfg) return 0 ;;
    # Cấu hình mà công cụ test, lint, typecheck tự nạp
    vitest.config.* | vitest.workspace.* | vitest.setup.* | vite.config.* | postcss.config.* | \
      eslint.config.* | prettier.config.* | tsconfig*.json | jsconfig.json | conftest.py | pytest.ini | \
      pytest.toml | tox.ini | ruff.toml | pyrightconfig.json | mypy.ini) return 0 ;;
    # Python tự chạy lúc khởi động
    sitecustomize.py | usercustomize.py | *.pth) return 0 ;;
  esac
  return 1
}

# check_path <đường dẫn>
check_path() {
  local p="$1"
  if [[ "$p" == *[[:cntrl:]]* || "$p" == *\"* || "$p" == *\\* ]]; then
    add "đường dẫn có ký tự không được phép: $p"
  elif [[ "$p" == /* || "/$p/" == */../* ]]; then
    add "đường dẫn tuyệt đối hoặc có ..: $p"
  elif [[ "$mode" == build ]]; then
    if build_forbidden "$p"; then add "chế độ build cấm sửa: $p"; fi
  elif [[ "$p" != "spec/$issue.md" && "$p" != "tests/acceptance/$issue/"?* ]]; then
    add "ngoài vùng cho phép của issue $issue: $p"
  elif [[ "$p" == tests/* ]] && [[ "/$p" == */.* || ! "${p##*/}" =~ ^(.*\.test\.ts|test_.*\.py)$ ]]; then
    # Danh sách cho phép: CLAUDE.md, conftest.py, .gitattributes... có thể lái agent hay công cụ.
    add "trong thư mục test chỉ nhận *.test.ts hoặc test_*.py, không có thành phần ẩn: $p"
  fi
}

paths=()
while IFS= read -r -d '' rec; do
  rest="${rec#*$'\t'}"
  [[ "$rec" != -$'\t'* ]] || add "file binary: ${rest#*$'\t'}"
  paths+=("${rest#*$'\t'}")
done < <(cat "$tmp/forward" "$tmp/reverse")
(( ${#paths[@]} > 0 )) || die "patch rỗng: không có file nào"
for p in "${paths[@]}"; do check_path "$p"; done

while IFS= read -r line; do
  case "$line" in
    " create mode 120000 "* | " delete mode 120000 "*) add "symlink:$line" ;;
    " create mode 160000 "* | " delete mode 160000 "*) add "submodule:$line" ;;
    " create mode 100755 "*) add "tạo file thực thi:$line" ;;
    " mode change "*) add "đổi quyền:$line" ;;
  esac
done <"$tmp/summary"

if [[ "$mode" == plan ]]; then
  # Sửa SPEC đã merge nằm ngoài phạm vi TASK-009.
  run ls-tree "$tmp/entry" ls-tree HEAD -- "spec/$issue.md"
  [[ ! -s "$tmp/entry" ]] || add "spec/$issue.md đã có, chế độ plan không sửa SPEC đã merge"
fi

# Không đi xuyên qua symlink hay file có sẵn.
for p in "${paths[@]}"; do
  prefix="" rest="$p"
  while [[ "$rest" == */* ]]; do
    prefix="${prefix:+$prefix/}${rest%%/*}"
    rest="${rest#*/}"
    run ls-tree "$tmp/entry" --literal-pathspecs ls-tree HEAD -- "$prefix"
    entry="$(<"$tmp/entry")"
    [[ -z "$entry" || "$entry" == "040000 tree "* ]] || add "ghi xuyên qua symlink hoặc file có sẵn: $p"
  done
done

# Áp vào index tạm, object mới ghi vào kho tạm: repo không đổi.
run "rev-parse objects" "$tmp/objdir" rev-parse --git-path objects
objects="$(<"$tmp/objdir")"
[[ "$objects" == /* ]] || objects="$root/$objects"
mkdir "$tmp/objects"
export GIT_INDEX_FILE="$tmp/index" GIT_OBJECT_DIRECTORY="$tmp/objects" \
  GIT_ALTERNATE_OBJECT_DIRECTORIES="$objects"
run read-tree "$tmp/out" read-tree HEAD
run "apply --cached" "$tmp/out" "${apply[@]}" --cached "$tmp/patch"

diff=(diff-index --cached --no-renames --ignore-submodules=none -z)
run "diff-index --raw" "$tmp/raw" "${diff[@]}" --raw HEAD
# numstat là lệnh duy nhất ở đây nhận diện binary theo .gitattributes: `-diff` biến file chữ thành
# binary, `diff` giấu byte NUL. Đọc thuộc tính từ cây rỗng để git xét theo nội dung. Các lệnh apply
# giữ nguyên thuộc tính, vì chúng phải khớp với bản checkout (vd eol).
run "hash-object" "$tmp/empty" hash-object -t tree /dev/null
run "diff-index --numstat" "$tmp/stat" --attr-source="$(<"$tmp/empty")" "${diff[@]}" --numstat HEAD

has_spec=0 has_test=0 changed=0
while IFS= read -r -d '' meta && IFS= read -r -d '' p; do
  changed=1
  read -r old new _ _ status <<<"${meta#:}"
  check_path "$p"
  case "$old $new" in
    *120000*) add "symlink: $p" ;;
    *160000*) add "submodule: $p" ;;
    "000000 100755") add "tạo file thực thi: $p" ;;
    "000000 100644" | "100644 000000" | "100755 000000" | "100644 100644" | "100755 100755") ;;
    *) add "đổi quyền hoặc loại file ($old -> $new): $p" ;;
  esac
  if [[ "$status" != D ]]; then
    [[ "$p" != "spec/$issue.md" ]] || has_spec=1
    [[ "$p" != "tests/acceptance/$issue/"?* ]] || has_test=1
  fi
done <"$tmp/raw"
(( changed )) || add "patch rỗng: không đổi gì"

files=0 lines=0
while IFS= read -r -d '' rec; do
  if [[ "$rec" == -$'\t'* ]]; then
    add "file binary: ${rec##*$'\t'}"
    continue
  fi
  IFS=$'\t' read -r added deleted _ <<<"$rec"
  files=$((files + 1)) lines=$((lines + added + deleted))
done <"$tmp/stat"

[[ "$size" == S ]] || add "chế độ $mode chỉ nhận cỡ S, được duyệt: $size"
if [[ "$mode" == plan ]]; then
  (( has_spec )) || add "thiếu spec/$issue.md"
  (( has_test )) || add "thiếu test trong tests/acceptance/$issue/"
else
  # publish đổi thêm dòng status của SPEC: 1 file, 2 dòng.
  files=$((files + 1)) lines=$((lines + 2))
  (( files <= 5 )) || add "vượt cỡ S: $files file (tối đa 5, đã tính SPEC)"
  (( lines <= 150 )) || add "vượt cỡ S: $lines dòng thêm và xoá (tối đa 150, đã tính SPEC)"
fi

# Front-matter chỉ gồm đúng ba dòng id, status, size, mỗi khoá một lần. Chặt như vậy để
# acceptance.sh và acceptance_report.py không thể đọc ra giá trị khác.
check_spec() {
  local line n=0 closed=0 ids=0 statuses=0 sizes=0 tail='( +#.*)?$'
  local re_id="^id: ($issue|\"$issue\"|'$issue')$tail"
  local re_status="^status: approved$tail" re_size="^size: S$tail"
  while IFS= read -r line || [[ -n "$line" ]]; do
    n=$((n + 1))
    if (( n == 1 )); then
      [[ "$line" == --- ]] || break
    elif [[ "$line" == *[[:cntrl:]]* ]]; then
      add "SPEC: front-matter có ký tự điều khiển: $line"
    elif [[ "$line" == --- ]]; then
      closed=1
      break
    elif [[ "$line" =~ $re_id ]]; then ids=$((ids + 1))
    elif [[ "$line" =~ $re_status ]]; then statuses=$((statuses + 1))
    elif [[ "$line" =~ $re_size ]]; then sizes=$((sizes + 1))
    else add "SPEC: dòng front-matter không hợp lệ: $line"
    fi
  done <"$1"
  (( closed )) || { add "SPEC: thiếu front-matter ở đầu file"; return 0; }
  (( ids == 1 )) || add "SPEC: cần đúng một dòng id: $issue"
  (( statuses == 1 )) || add "SPEC: cần đúng một dòng status: approved"
  (( sizes == 1 )) || add "SPEC: cần đúng một dòng size: S"
}
if [[ "$mode" == plan ]] && (( has_spec )); then
  run cat-file "$tmp/spec" cat-file blob ":spec/$issue.md"
  check_spec "$tmp/spec"
fi

# Cuối cùng: áp được lên đúng bản checkout mà publish sẽ dùng.
unset GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
run "apply --check" "$tmp/out" "${apply[@]}" --check --index "$tmp/patch"
finish
