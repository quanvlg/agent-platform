#!/usr/bin/env bash
# Kiểm patch của AI trên một bản sao tạm của repo sản phẩm.
# Dùng: verify.sh <plan|build> <issue> <patch> <repo>
#   repo là gốc checkout tại base_sha, đã cài thư viện bằng action setup.
# Kết quả là MÃ THOÁT: 0 pass | 14 fail_code (sửa code được) | 15 fail_infra | 2 sai tham số.
# Mã khác cũng phải coi là fail_infra. stdout có tên kết quả, chỉ để người đọc: code của AI chạy cùng
# user nên ghi được vào đó. Lý do ra stderr, output của lệnh con vào $OUT/verify.log (không tin cậy).
# Env: OUT, VERIFY_TIMEOUT (giây cho mỗi lệnh, mặc định 180).
#
# Lệnh con chạy code do AI viết: không nhận biến của Actions, không giữ stdout của script này, và
# mọi tiến trình con cháu bị dừng trước khi sang bước sau. Nó vẫn chạy cùng user, nên kết quả ở đây
# không thay cho CI chạy lại trên PR.
set -euo pipefail

usage() { echo "Dùng: OUT=<dir> verify.sh <plan|build> <issue> <patch> <repo>" >&2; exit 2; }

(( $# == 4 )) || usage
mode="$1" issue="$2" patch="$3" repo="$4"
[[ "$mode" == plan || "$mode" == build ]] || usage
[[ "$issue" =~ ^[1-9][0-9]*$ ]] || usage
[[ -f "$patch" && -d "$repo" && -n "${OUT:-}" ]] || usage
limit="${VERIFY_TIMEOUT:-180}"
[[ "$limit" =~ ^[1-9][0-9]*$ ]] || usage

ci_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../ci" && pwd)"
mkdir -p "$OUT"
log="$(cd "$OUT" && pwd)/verify.log"
: >"$log"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
code="" # mã thoát của kết quả, chỉ finish đặt
# shellcheck disable=SC2329,SC2317  # gọi qua trap
cleanup() {
  local rc=$?
  # Bash 3.2 có thể thoát 0 khi chết vì set -u và có trap EXIT: chỉ finish mới được thoát 0 hay 14.
  if [[ -n "$code" ]]; then rc="$code"; elif (( rc == 0 || rc == 14 )); then rc=1; fi
  { chmod -R u+w "$tmp" && rm -r "$tmp"; } || rc=1
  exit "$rc"
}
trap cleanup EXIT
work="$tmp/repo"
mkdir "$tmp/home" "$work"

# finish <kết quả> [lý do]: nơi duy nhất in ra stdout và đặt mã thoát.
finish() {
  [[ -z "${2:-}" ]] || echo "verify: $2" >&2
  echo "$1"
  case "$1" in
    pass) code=0 ;;
    fail_code) code=14 ;;
    *) code=15 ;;
  esac
  exit "$code"
}
infra() { finish fail_infra "$1"; }

# Chạy một lệnh, giới hạn thời gian, rồi dừng MỌI con cháu. Trên Linux, subreaper giữ cả daemon đã
# tách session làm con của tiến trình này. macOS không có, nên chỉ bắt được tiến trình đã thấy khi quét.
# Mã thoát: của lệnh | 124 hết giờ | 125 không dừng hết được | 127 không có lệnh | 128+n bị tín hiệu.
supervisor='
import ctypes, os, select, signal, subprocess, sys, time

KEEP = 1000000
linux = sys.platform == "linux"
if linux and ctypes.CDLL(None).prctl(36, 1, 0, 0, 0) != 0:
    sys.exit(125)
me = os.getpid()
seen = set()


def table():
    rows = {}
    if linux:
        for name in os.listdir("/proc"):
            if name.isdigit():
                try:
                    with open("/proc/%s/stat" % name, "rb") as f:
                        rows[int(name)] = int(f.read().rsplit(b")", 1)[1].split()[1])
                except (OSError, IndexError):
                    pass
        return rows
    ps = subprocess.Popen(["/bin/ps", "-A", "-o", "pid=,ppid="], stdout=subprocess.PIPE)
    for line in ps.communicate()[0].splitlines():
        pid, ppid = line.split()
        if int(pid) != ps.pid:
            rows[int(pid)] = int(ppid)
    return rows


def descendants():
    rows = table()
    found = {p for p in seen if p in rows}
    grew = True
    while grew:
        more = {p for p, parent in rows.items() if parent == me or parent in found} - found - {me}
        grew = bool(more)
        found |= more
    seen.clear()
    seen.update(found)
    return found


def reap():
    global code
    while True:
        try:
            pid, status = os.waitpid(-1, os.WNOHANG)
        except ChildProcessError:
            return
        if pid == 0:
            return
        if pid == main.pid:
            code = -os.WTERMSIG(status) if os.WIFSIGNALED(status) else os.WEXITSTATUS(status)


def drain():
    global tail
    while True:
        try:
            data = os.read(out, 65536)
        except BlockingIOError:
            return
        if not data:
            return
        tail += data
        if len(tail) > 2 * KEEP:
            tail = tail[-KEEP:]


limit, log, command = float(sys.argv[1]), sys.argv[2], sys.argv[3:]
code, tail = None, b""
out, inp = os.pipe()
os.set_blocking(out, False)
try:
    main = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=inp, stderr=inp, start_new_session=True)
except OSError:
    sys.exit(127)
os.close(inp)
deadline = time.monotonic() + limit
while code is None and time.monotonic() < deadline:
    select.select([out], [], [], 0.05)
    drain()
    if not linux:
        descendants()
    reap()
    time.sleep(0.01)
result = 124 if code is None else code if code >= 0 else 128 - code

stop_by = time.monotonic() + 10
while True:
    left = descendants()
    if not left:
        break
    if time.monotonic() > stop_by:
        result = 125
        break
    for pid in left:
        try:
            os.kill(pid, signal.SIGKILL)
        except OSError:
            pass
    drain()
    reap()
    time.sleep(0.02)
drain()
with open(log, "ab") as f:
    f.write(tail[-KEEP:] + b"\n")
main.returncode = result
sys.exit(result)
'

# Chỉ các biến này tới lệnh con. Không có GITHUB_OUTPUT, GITHUB_ENV, token.
# Không ghi __pycache__: nó nằm cạnh test chấp nhận và làm seal bên dưới báo nhầm.
child_env=(PATH="$PATH" HOME="$tmp/home" CI=true LANG=C.UTF-8 PYTHONDONTWRITEBYTECODE=1
  UV_CACHE_DIR="${UV_CACHE_DIR:-${HOME:-}/.cache/uv}"
  UV_PYTHON_INSTALL_DIR="${UV_PYTHON_INSTALL_DIR:-${HOME:-}/.local/share/uv/python}")
[[ -z "${TMPDIR:-}" ]] || child_env+=(TMPDIR="$TMPDIR")
[[ -z "${UV_PYTHON:-}" ]] || child_env+=(UV_PYTHON="$UV_PYTHON")

# supervise <lệnh...>: chạy trong bản tạm, đặt $rc.
supervise() {
  echo "== $*" >>"$log"
  rc=0
  (cd "$work" && exec env -i "${child_env[@]}" python3 -I -c "$supervisor" "$limit" "$log" "$@") \
    >/dev/null 2>&1 || rc=$?
}

# check <tên> <mã coi là lỗi hạ tầng, cách nhau bằng dấu cách> <lệnh...>
check() {
  local name="$1" infra_codes="$2"
  shift 2
  supervise "$@"
  (( rc != 0 )) || return 0
  (( rc != 124 )) || infra "$name chạy quá ${limit}s"
  if (( rc >= 125 )) || [[ " $infra_codes " == *" $rc "* ]]; then
    infra "$name không chạy được (mã $rc)"
  fi
  finish fail_code "$name đỏ (mã $rc)"
}

need() { command -v "$1" >/dev/null 2>&1 || infra "thiếu công cụ $1"; }

for tool in git jq python3; do need "$tool"; done

# --- Bản tạm ---
# Không chép .venv: nó trỏ cứng về repo gốc, nên sẽ kiểm nhầm code cũ.
shopt -s dotglob nullglob
for entry in "$repo"/*; do
  [[ "${entry##*/}" != .venv ]] || continue
  cp -RP "$entry" "$work/" || infra "không chép được repo"
done
shopt -u dotglob nullglob

has_ts=0 has_py=0
[[ ! -f "$work/package.json" ]] || has_ts=1
[[ ! -f "$work/pyproject.toml" ]] || has_py=1
(( has_ts || has_py )) || infra "không thấy package.json lẫn pyproject.toml"
if (( has_ts )); then
  need npm
  need npx
  [[ -x "$work/node_modules/.bin/vitest" ]] || infra "chưa cài vitest trong node_modules"
fi
if (( has_py )); then
  need uv
  # Trước khi áp patch, để không chạy code của AI lúc cài.
  supervise uv sync --frozen --all-packages --all-groups
  (( rc == 0 )) || infra "không cài được thư viện Python (mã $rc)"
  for tool in ruff pyright pytest; do
    [[ -x "$work/.venv/bin/$tool" ]] || infra "chưa cài $tool trong .venv"
  done
fi

patch_abs="$(cd "$(dirname "$patch")" && pwd)/$(basename "$patch")"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
  git -C "$work" apply --whitespace=nowarn "$patch_abs" >>"$log" 2>&1 || infra "patch không áp được"

spec="$work/spec/$issue.md"
[[ -f "$spec" && ! -L "$spec" ]] || finish fail_code "không có spec/$issue.md sau khi áp patch"

# --- Kiểm tra ---
if [[ "$mode" == build ]]; then
  # Chỉ đổi giá trị ở dòng status đầu tiên trong front-matter, giữ phần còn lại của dòng.
  awk '
    NR == 1 && $0 != "---" { exit 1 }
    NR > 1 && $0 == "---" { closed = 1 }
    !closed && !done && /^status: approved( |$)/ { sub(/approved/, "done"); done = 1 }
    { print }
    END { if (!done) exit 1 }
  ' "$spec" >"$tmp/spec" || infra "spec/$issue.md không ở trạng thái approved"
  cat "$tmp/spec" >"$spec"
fi

# seal: dấu của SPEC, test chấp nhận và script chấm. Lệnh con không được đổi chúng giữa chừng.
sha() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }
seal() {
  (
    cd "$work"
    for dir in spec tests/acceptance "$ci_dir"; do
      [[ ! -d "$dir" ]] || find "$dir" ! -type d -print0
    done | LC_ALL=C sort -z | while IFS= read -r -d '' f; do
      if [[ -L "$f" ]]; then printf 'link %s\n' "$f"; else sha "$f"; fi
    done | sha
  )
}
# Từ đây chạy code của AI. Bash đọc script dần theo dòng, nên gói cả phần còn lại vào một hàm:
# code đó có ghi đè file này thì cũng không đổi được các bước sau.
main() {
  local name
  sealed="$(seal)"

  if [[ "$mode" == build ]]; then
    if (( has_ts )); then
      steps=(format:check lint typecheck test:coverage)
      for name in "${steps[@]}"; do
        jq -e --arg n "$name" '.scripts[$n] | type == "string" and length > 0' "$work/package.json" \
          >/dev/null 2>&1 || infra "package.json thiếu script $name"
      done
      for name in "${steps[@]}"; do check "npm run $name" "" npm run "$name"; done
    fi
    if (( has_py )); then
      check "ruff format" "" uv run --frozen ruff format --check
      check "ruff check" "" uv run --frozen ruff check
      # pyright: 2 lỗi nghiêm trọng, 3 cấu hình, 4 tham số. pytest: 4 sai cách gọi.
      check pyright "2 3 4" uv run --frozen pyright
      check pytest "4" uv run --frozen pytest --ignore=tests/acceptance --cov --cov-report=xml:coverage.xml
    fi
    [[ "$(seal)" == "$sealed" ]] || infra "SPEC, test chấp nhận hoặc script chấm bị đổi khi đang chạy kiểm tra"
  fi

  check "test chấp nhận" "" "$ci_dir/acceptance.sh"
  [[ "$(seal)" == "$sealed" ]] || infra "SPEC, test chấp nhận hoặc script chấm bị đổi khi đang chạy kiểm tra"
  finish pass
}
# main luôn thoát qua finish, nên Bash không đọc tiếp file sau dòng này.
main
