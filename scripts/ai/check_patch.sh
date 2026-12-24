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

# Bash không kiểm đúng được byte NUL và Unicode, nên phần đó dùng Python, chỉ thư viện chuẩn (ADR-008).
#   show: chép stdin ra stdout, đổi ký tự ẩn thành <U+XXXX>.
#   check <repo> <diff --raw -z> <ls-files -z>: in mỗi lý do từ chối một dòng, đường dẫn đã làm sạch.
# Đường dẫn và nội dung là dữ liệu thù địch. Lỗi bất kỳ thì thoát khác 0, nơi gọi coi là không đạt.
# shellcheck disable=SC2016  # mã Python, không phải biến shell
unicode_check='
import re, subprocess, sys, unicodedata

# Người duyệt không thấy nhưng model và trình biên dịch đọc được: Default_Ignorable_Code_Point của
# Unicode, thêm U+FFF9-FFFB, điều khiển chữ Ai Cập và U+16FE4 (hợp lệ trong tên biến). ZWJ, U+FE0E và U+FE0F xét riêng vì emoji cần.
HIDDEN = ("\u00ad\u034f\u061c\u115f\u1160\u17b4\u17b5\u180b-\u180f\u200b\u200c\u200e\u200f"
          "\u202a-\u202e\u2060-\u206f\u3164\ufe00-\ufe0d\ufeff\uffa0\ufff0-\ufffb"
          "\U00013430-\U00013455\U00016fe4\U0001bca0-\U0001bca3\U0001d173-\U0001d17a\U000e0000-\U000e0fff")
BAD = re.compile("\0|\r(?!\n)|[\u2028\u2029%s]" % HIDDEN)
UNSAFE = re.compile("[\0-\x1f\x7f-\x9f\u200d\u2028\u2029\ud800-\udfff%s]" % HIDDEN)
ZWJ = "\u200d"
VS = "[\ufe0e\ufe0f]"
# Emoji ngoài nhóm So đi cùng U+FE0F: hai dấu chấm than, chấm than hỏi, mũi tên hai chiều, gạch sóng, ô vuông.
# Không thêm chữ, số hay dấu dùng được trong tên biến.
OTHER_EMOJI = "\u203c\u2049\u2194\u3030\u25fb\u25fc\u25fd\u25fe"
# Màu da và cách hiển thị đứng giữa emoji và ZWJ.
MODIFIER = "\ufe0e\ufe0f\U0001f3fb\U0001f3fc\U0001f3fd\U0001f3fe\U0001f3ff"


def code(c):
    return "U+%04X" % ord(c)


def folds_to_ascii(c):
    """Vd. U+212A (Kelvin) thành k, U+017F thành s: danh sách đường dẫn cấm không nhận ra."""
    return ord(c) > 127 and any(ord(f) < 128 for f in c.casefold())


def show(text):
    return "".join("<%s>" % code(c) if UNSAFE.match(c) or folds_to_ascii(c) else c for c in text)


def is_emoji(c):
    # U+2194 là mũi tên trong emoji lắc đầu, nhóm Sm.
    return c == "\u2194" or unicodedata.category(c) == "So"


def bad_char(text):
    """Ký tự bị cấm đầu tiên, hoặc None. ZWJ chỉ được nằm giữa hai emoji; U+FE0E, U+FE0F chỉ được
    đứng ngay sau emoji hoặc trong phím số (1 + U+FE0F + U+20E3)."""
    found = BAD.search(text)
    if found:
        return found.group()
    for m in re.finditer(ZWJ, text):
        i = m.start() - 1
        while i >= 0 and text[i] in MODIFIER:
            i -= 1
        if i < 0 or not is_emoji(text[i]) or not is_emoji(text[m.end():m.end() + 1] or "x"):
            return ZWJ
    for m in re.finditer(VS, text):
        before = text[m.start() - 1:m.start()] or "x"
        keycap = before in "0123456789#*" and text[m.end():m.end() + 1] == "\u20e3"
        if not (keycap or before in OTHER_EMOJI or is_emoji(before)):
            return m.group()
    return None


def key(path):
    """Hai đường dẫn cùng khoá là một file trên ổ đĩa không phân biệt hoa thường hay dạng Unicode."""
    return unicodedata.normalize("NFD", unicodedata.normalize("NFD", path).casefold())


def prefixes(path):
    parts = path.split("/")
    return ["/".join(parts[:i + 1]) for i in range(len(parts))]


def read(name):
    with open(name, "rb") as f:
        return f.read().decode("utf-8", "surrogateescape").split("\0")[:-1]


def check(root, raw, index):
    spellings = {}
    for path in read(index):
        for prefix in prefixes(path):
            spellings.setdefault(key(prefix), set()).add(prefix)
    raw = read(raw)
    if len(raw) % 2:
        raise ValueError("diff --raw thiếu trường")
    for meta, path in zip(raw[::2], raw[1::2]):
        _, mode, _, oid, status = meta.split(" ")
        if status == "D":
            continue
        if status == "A":
            for c in path:
                if "\udc80" <= c <= "\udcff":
                    yield "đường dẫn không phải UTF-8: " + path
                    break
                if folds_to_ascii(c):
                    yield "đường dẫn có ký tự dễ nhầm với ASCII %s: %s" % (code(c), path)
            c = bad_char(path)
            if c:
                yield "đường dẫn có ký tự ẩn %s: %s" % (code(c), path)
            if any(len(spellings[key(prefix)]) > 1 for prefix in prefixes(path)):
                yield "trùng đường dẫn khác khi không phân biệt hoa thường: " + path
        if mode == "160000":
            continue
        blob = subprocess.run(["git", "-C", root, "cat-file", "blob", oid],
                              stdout=subprocess.PIPE, check=True).stdout
        try:
            text = blob.decode("utf-8")
        except UnicodeDecodeError:
            yield "file không phải UTF-8: " + path
            continue
        c = bad_char(text[1:] if text.startswith("\ufeff") else text)
        if c:
            note = " (CR không đi cùng LF)" if c == "\r" else ""
            yield "nội dung có ký tự bị cấm %s%s: %s" % (code(c), note, path)


sys.stdout.reconfigure(encoding="utf-8")
if sys.argv[1] == "show":
    # Không dùng splitlines(): hàm đó cắt cả ở U+2028 và U+0085.
    for line in sys.stdin.buffer.read().decode("utf-8", "replace").rstrip("\n").split("\n"):
        print(show(line))
else:
    for reason in check(*sys.argv[2:]):
        print(show(reason))
'

reasons=()
add() { reasons+=("$(clean "$1")"); }
finish() {
  if (( ${#reasons[@]} == 0 )); then
    passed=1
    exit 0
  fi
  local out
  out="$(printf 'patch_forbidden: %s\n' "${reasons[@]}" | awk '!seen[$0]++' |
    python3 -I -S -c "$unicode_check" show)" || out="patch_forbidden: không in được lý do, python3 lỗi"
  printf '%s\n' "$out" >&2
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
# Kiểm trước mọi lệnh git. Patch thật cỡ S khoảng 12 KB; 150 dòng x 100 ký tự x 3 byte là 45 KB.
bytes="$(wc -c <"$tmp/patch")"
(( bytes <= 65536 )) || die "patch quá lớn: $((bytes)) byte (tối đa 65536)"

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
  elif [[ "$p" == tests/* ]] && { [[ ! "$p" =~ ^([A-Za-z0-9._-]{1,64}/)*[A-Za-z0-9._-]{1,64}$ ]] ||
    [[ "/$p" == */node_modules/* || "/$p" == */__pycache__/* ]]; }; then
    # Tên file đi vào prompt của Worker ngoài thẻ dữ liệu. Tập con của tên mà acceptance.sh nhận.
    add "tên test chỉ gồm chữ không dấu, số và . _ -, mỗi phần tối đa 64 ký tự, ngoài node_modules và __pycache__: $p"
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

# Git chỉ đếm dòng theo LF và chỉ tìm NUL ở 8000 byte đầu. Giới hạn còn lại: một dòng dài vẫn tính là
# 1 dòng (tối đa bằng trần của patch), người duyệt PR phải để ý.
run ls-files "$tmp/index-paths" ls-files --cached -z
python3 -I -S -c "$unicode_check" check "$root" "$tmp/raw" "$tmp/index-paths" >"$tmp/content" 2>/dev/null ||
  die "không kiểm được nội dung patch (python3 hoặc git cat-file lỗi)"
while IFS= read -r line; do add "$line"; done <"$tmp/content"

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
