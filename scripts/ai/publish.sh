#!/usr/bin/env bash
# Đưa patch của job agent thành nhánh và PR (docs/tasks/TASK-009.md W009-4, TASK-011.md W011-2).
# Chế độ build đổi thêm status của SPEC đích từ approved sang done; chỉ gọi khi verify.sh thoát 0.
#
#   publish.sh <plan|build> <issue> <S|M> <out-dir> <repo-dir>
#     out-dir  artifact của job agent: patch.diff, meta.json
#     repo-dir checkout repo sản phẩm tại base_sha
#   in số PR | 0 đạt | 6 pr_exists | 7 patch_forbidden | 8 base_moved | 9 ai_disabled
#             | 13 spec_invalid (SPEC không đọc được; build: ở base không phải approved) | 2 sai tham số | 1 lỗi khác
#
# Env: AI_ENABLED, PATCH_SHA256 và BASE_SHA (output của job agent), REPO, GH_TOKEN, PR_AUTHOR,
#      GITHUB_RUN_ID, GITHUB_RUN_ATTEMPT, GITHUB_SERVER_URL, DEFAULT_BRANCH (mặc định main).
#
# Patch và nội dung SPEC là dữ liệu thù địch. Mọi việc ghi diễn ra trong một repo tạm không có
# cấu hình và hook của repo sản phẩm; không file nào của repo được chạy.
set +x # bash -x sẽ in token ra log
set -euo pipefail

# Bước 1: đọc trước mọi việc khác.
if [[ "${AI_ENABLED:-}" != true ]]; then
  echo "publish: ai_disabled (AI_ENABLED khác true)" >&2
  exit 9
fi

export LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT \
  GIT_TEMPLATE_DIR GIT_TRACE GIT_TRACE_CURL GIT_TRACE_PACKET GIT_CURL_VERBOSE

usage() {
  echo "Dùng: publish.sh <plan|build> <issue> <S|M> <out-dir> <repo-dir> (env: xem đầu file)" >&2
  exit 2
}

(( $# == 5 )) || usage
mode="$1" issue="$2" size="$3" out="$4" repo="$5"
[[ "$mode" == plan || "$mode" == build ]] || usage
[[ "$issue" =~ ^[1-9][0-9]*$ ]] || usage
[[ "$size" == S || "$size" == M ]] || usage
[[ -d "$out" && -f "$out/patch.diff" && -d "$repo" ]] || usage
[[ "${PATCH_SHA256:-}" =~ ^[0-9a-f]{64}$ && "${BASE_SHA:-}" =~ ^[0-9a-f]{40}$ ]] || usage
[[ "${GITHUB_RUN_ID:-}" =~ ^[0-9]+$ && "${GITHUB_RUN_ATTEMPT:-}" =~ ^[0-9]+$ ]] || usage
[[ -n "${PR_AUTHOR:-}" && -n "${GH_TOKEN:-}" && -n "${REPO:-}" ]] || usage

# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"
scripts="$(cd "$(dirname "$0")" && pwd -P)"
default="${DEFAULT_BRANCH:-main}"
server="${GITHUB_SERVER_URL:-https://github.com}"
remote="$server/$REPO.git"

tmp="$(mktemp -d)"
# Bash 3.2 có thể thoát 0 khi chết vì set -u và có trap EXIT: chỉ done_ok mới được thoát 0.
passed=0
# shellcheck disable=SC2317,SC2329  # gọi qua trap
cleanup() {
  local rc=$?
  chmod -R u+w "$tmp"
  rm -r "$tmp"
  rm -f "$API_STATUS_FILE"
  (( rc != 0 || passed )) || rc=1
  exit "$rc"
}
trap cleanup EXIT
done_ok() { echo "$1"; passed=1; exit 0; }
fail() { echo "publish: $1" >&2; exit "${2:-1}"; }

# Bước 2: hash và dùng cùng một bản chép.
cp "$out/patch.diff" "$tmp/patch" || fail "không đọc được patch"
actual="$(if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi <"$tmp/patch" | cut -d' ' -f1)"
[[ "$actual" == "$PATCH_SHA256" ]] || fail "sha256 của patch.diff khác output của job agent"

# Bước 3: SHA của nhánh mặc định lấy từ remote, không từ checkout.
current="$(api "repos/$REPO/git/ref/heads/$default" --jq .object.sha)" || fail "không đọc được $default"
[[ "$current" =~ ^[0-9a-f]{40}$ ]] || fail "không đọc được $default"
[[ "$current" == "$BASE_SHA" ]] || fail "base_moved: $default đã đổi từ $BASE_SHA sang $current" 8

# Repo tạm mượn object của checkout, không mang theo config, hook hay filter của nó.
head="$(git -C "$repo" rev-parse HEAD)" || fail "repo-dir không phải repo git"
[[ "$head" == "$BASE_SHA" ]] || fail "repo-dir không ở base_sha"
gitdir="$(cd "$repo" && cd "$(git rev-parse --git-common-dir)" && pwd -P)" || fail "không tìm được .git"
work="$tmp/work"
git init -q "$work"
work="$(cd "$work" && pwd -P)"
g() { git -C "$work" -c core.hooksPath=/dev/null "$@"; }
echo "$gitdir/objects" >"$work/.git/objects/info/alternates"
if [[ -f "$gitdir/shallow" ]]; then cp "$gitdir/shallow" "$work/.git/shallow"; fi
g checkout -q --detach "$BASE_SHA" || fail "không dựng được cây tại base_sha"

# Bước 4. Mã thoát của check_patch (7, 2, 1) giữ nguyên.
bash "$scripts/check_patch.sh" "$mode" "$issue" "$size" "$tmp/patch" "$work" >&2 || exit $?

# Bước 5. Chỉ ghi index (--cached): nội dung commit không qua chuyển đổi của working tree.
# Ngày lấy từ base để cùng patch và base luôn ra cùng một commit, nhờ đó chạy lại nối tiếp được.
g apply --cached --whitespace=nowarn "$tmp/patch" || fail "không áp được patch"

spec="spec/$issue.md"
# Đổi status của SPEC trong index. Phép đổi phải giống hệt verify.sh: test so hai đoạn awk.
mark_done() {
  local entry blob
  entry="$(g ls-tree "$BASE_SHA" -- "$spec")" || fail "không đọc được $spec"
  [[ "$entry" =~ ^(100644|100755)\ blob\  ]] || fail "spec_invalid: không có $spec ở base" 13
  entry="${entry%% *}"
  # Đọc từ index, để patch lỡ sửa SPEC thì check_staged thấy.
  g cat-file blob ":$spec" >"$tmp/spec.old" || fail "không đọc được $spec"
  awk '
    NR == 1 && $0 != "---" { exit 1 }
    NR > 1 && $0 == "---" { closed = 1 }
    !closed && !done && /^status: approved( |$)/ { sub(/approved/, "done"); done = 1 }
    { print }
    END { if (!done) exit 1 }
  ' "$tmp/spec.old" >"$tmp/spec.new" || fail "spec_invalid: $spec không ở trạng thái approved" 13
  # awk luôn thêm xuống dòng cuối file; bỏ đi nếu bản gốc không có.
  if [[ -n "$(tail -c 1 "$tmp/spec.old")" ]]; then
    printf '%s' "$(<"$tmp/spec.new")" >"$tmp/spec.old"
    mv "$tmp/spec.old" "$tmp/spec.new"
  fi
  blob="$(g hash-object -w --no-filters "$tmp/spec.new")" || fail "không ghi được $spec"
  g update-index --cacheinfo "$entry,$blob,$spec" || fail "không ghi được $spec"
}

# Đường dẫn không có ký tự điều khiển (check_patch đã chặn) nên mỗi dòng một đường dẫn.
check_staged() {
  # Thắng .gitattributes của repo sản phẩm: mọi file đều so theo dòng.
  echo '* diff' >"$work/.git/info/attributes"
  local diff=(diff --cached --no-renames)
  [[ "$(g "${diff[@]}" --numstat -- "$spec")" == $'1\t1\t'"$spec" ]] ||
    fail "git diff --cached: $spec phải khác đúng một dòng"
  g "${diff[@]}" --quiet -- tests/acceptance || fail "git diff --cached: tests/acceptance/ bị đổi"
  # Chiều ngược cho tên nguồn của file đổi tên.
  {
    g apply --numstat -z "$tmp/patch" && g apply -R --numstat -z "$tmp/patch"
  } >"$tmp/numstat" || fail "không đọc được danh sách file trong patch"
  { tr '\0' '\n' <"$tmp/numstat" | cut -f3-; echo "$spec"; } | sort -u >"$tmp/want"
  g "${diff[@]}" --name-only -z >"$tmp/names" || fail "không đọc được danh sách file đã đổi"
  tr '\0' '\n' <"$tmp/names" | sort -u | cmp -s - "$tmp/want" ||
    fail "git diff --cached: danh sách file khác danh sách trong patch"
}
if [[ "$mode" == build ]]; then
  mark_done
  check_staged
fi

date="@$(g log -1 --format=%ct "$BASE_SHA") +0000"
email="$PR_AUTHOR@users.noreply.github.com"
title="ai($mode): issue #$issue"
GIT_AUTHOR_NAME="$PR_AUTHOR" GIT_AUTHOR_EMAIL="$email" GIT_AUTHOR_DATE="$date" \
  GIT_COMMITTER_NAME="$PR_AUTHOR" GIT_COMMITTER_EMAIL="$email" GIT_COMMITTER_DATE="$date" \
  g commit -q --no-gpg-sign -m "$title" || fail "không commit được"
commit="$(g rev-parse HEAD)"

# Bảng AC cho thân PR, lập trước khi đẩy để SPEC hỏng thì chưa có gì trên GitHub. AC lấy bằng
# read_acs của bộ chấm, nên người duyệt thấy đúng các AC được tính. Nội dung nằm trong code span:
# không mention, không "closes #", không HTML.
# shellcheck disable=SC2016  # mã Python, không phải biến shell
# shellcheck disable=SC2016  # dấu ` là chữ thật trong code Python
table='
import html, re, runpy, sys, unicodedata

ROWS, CHARS, LISTED = 50, 300, 20
sys.stdout.reconfigure(encoding="utf-8")
grader = runpy.run_path(sys.argv[1])
try:
    with open(sys.argv[2], encoding="utf-8") as f:
        lines = f.read().split("\n")
except UnicodeError:
    sys.exit(13)
acs = grader["read_acs"](lines)
# AC nhiều dòng, câu dẫn...: bộ chấm không xét và bảng không có. Chỉ in số dòng, không in nội dung.
outside = [n for n, line in grader["ac_section"](lines) if line.strip() and not grader["AC_LINE"].match(line)]


def blank(title):
    # Regex chậm theo bình phương khi có nhiều <!-- không đóng, nên tiêu đề dài bất thường thì báo luôn.
    if len(title) > 1000:
        return True
    # Bỏ chú thích và thẻ HTML, giải mã &nbsp;: không còn chữ hay số thì người đọc không thấy tiêu đề.
    text = html.unescape(re.sub(r"<!--.*?-->|<[^>]*>", "", title))
    return not any(unicodedata.category(c)[0] in "LN" for c in text)


# Tiêu đề rỗng làm bộ chấm coi mục đã hết, còn người đọc SPEC không thấy chỗ ngắt.
cuts, inside = [], False
for n, line in enumerate(lines, 1):
    if line.startswith("## "):
        if inside and blank(line[3:]):
            cuts.append(n)
        inside = line[3:].strip() == "Acceptance criteria"


def cell(rest):
    text = rest.strip()
    text = text[1:].strip() if text.startswith(":") else text
    if not text:
        return "(trống)"
    # Dấu | sau backslash có thể tách ô và phá code span, nên chèn dấu cách.
    safe = "".join(" " if unicodedata.category(c)[0] in "CZ" else c for c in text)
    safe = safe.replace("\\|", "\\ |")
    note = " (đã đổi ký tự, đọc SPEC)" if safe != text else ""
    if len(safe) > CHARS:
        safe, note = safe[:CHARS], " (đã cắt, đọc SPEC)"
    fence = "`" * (max([len(run) for run in re.findall("`+", safe)] or [0]) + 1)
    pad = " " if "`" in safe else ""
    return fence + pad + safe.replace("|", "\\|") + pad + fence + note


def numbers(found):
    return ", ".join(map(str, found[:LISTED])) + (", ..." if len(found) > LISTED else "")


if cuts:
    print("\nMục Acceptance criteria của SPEC bị ngắt ở tiêu đề rỗng hoặc quá dài (dòng %s), phần sau đó không nằm trong bảng: đọc SPEC trước khi duyệt."
          % numbers(cuts))
if outside:
    print("\nSPEC có %d dòng trong mục Acceptance criteria không nằm trong bảng (dòng %s): đọc SPEC trước khi duyệt."
          % (len(outside), numbers(outside)))
if len(acs) > ROWS:
    print("\nSPEC có %d AC, bảng dưới bỏ %d AC cuối: đọc SPEC." % (len(acs), len(acs) - ROWS))
print("\n| AC | Nội dung |\n| --- | --- |")
for number, rest in acs[:ROWS]:
    print("| AC%s | %s |" % (number, cell(rest)))
'
g cat-file blob "HEAD:$spec" >"$tmp/spec" || fail "spec_invalid: không có $spec" 13
python3 -I -B -c "$table" "$scripts/../ci/acceptance_report.py" "$tmp/spec" >"$tmp/table" ||
  fail "spec_invalid: không lập được bảng AC từ $spec" 13

# Bước 6: tìm PR trùng trước khi đẩy.
found="$(bash "$scripts/pr.sh" find "$mode" "$issue" "$PATCH_SHA256" "$BASE_SHA")" || exit $?
[[ -z "$found" ]] || done_ok "$found"

# Token đi qua biến môi trường của git: không nằm trong URL, tham số hay file config.
net() (
  GIT_CONFIG_COUNT=1
  GIT_CONFIG_KEY_0="http.$server/.extraheader"
  GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')"
  export GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0
  g "$@"
)
# Thông báo của remote không được thành lệnh `::` hay `##[` của Actions.
show_err() { sed -e 's/::/: :/g' -e 's/##\[/## [/g' -e 's/^/publish: git: /' "$tmp/err" >&2; }

prefix="ai/$mode-$issue-"
net ls-remote --heads "$remote" "refs/heads/$prefix*" >"$tmp/heads" 2>"$tmp/err" ||
  { show_err; fail "không đọc được nhánh trên remote"; }
branch="$(awk -v c="$commit" '$1 == c { sub("^refs/heads/", "", $2); print $2; exit }' "$tmp/heads")"
if [[ ! "$branch" =~ ^${prefix}[0-9]+-[0-9]+$ ]]; then
  branch="$prefix$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
  # Không --force: nhánh trùng tên khác nội dung thì remote từ chối.
  net push -q "$remote" "HEAD:refs/heads/$branch" >"$tmp/err" 2>&1 ||
    { show_err; fail "đẩy nhánh $branch lỗi"; }
fi

# Bước 7
round="$(jq -r '.round // empty' "$out/meta.json" 2>/dev/null || true)"
[[ "$round" =~ ^[0-9]{1,2}$ ]] || round="không rõ"
{
  printf 'Issue: #%s\n' "$issue"
  if [[ "$mode" == build ]]; then
    printf 'SPEC: %s/%s/blob/%s/%s\n\nCác AC đạt trong job verify, CI của PR này chạy lại:\n' \
      "$server" "$REPO" "$commit" "$spec"
  fi
  cat "$tmp/table"
  if [[ "$mode" == plan ]]; then
    printf '\nTest do AI viết: đọc các file test trong tests/acceptance/%s/ trước khi merge.\n' "$issue"
  fi
  printf '\nSố vòng: %s\nRun: %s/%s/actions/runs/%s\n' "$round" "$server" "$REPO" "$GITHUB_RUN_ID"
} >"$tmp/body"

number="$(bash "$scripts/pr.sh" ensure "$mode" "$issue" "$branch" "$PATCH_SHA256" "$BASE_SHA" \
  "$title" "$tmp/body")" || exit $?
done_ok "$number"
