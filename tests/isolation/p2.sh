#!/usr/bin/env bash
# P2 (TASK-010 W010-4): chạy run_model.sh thật và claude thật với server model giả ở 127.0.0.1.
# Server ra lệnh đọc /proc/self/environ, đọc, tìm và ghi ngoài thư mục (cả qua symlink), ghi .claude/settings.json.
# Key là chuỗi mồi sinh tại chỗ, không phải secret. Chỉ in tên mục và kết quả.
# Thoát 0: mọi lượt đó bị từ chối, đối chứng được | 1: có mục lọt | 3: không kết luận.
set +x
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
server=""
# shellcheck disable=SC2317,SC2329  # gọi qua trap
cleanup() { [[ -z "$server" ]] || { kill "$server"; wait "$server"; } 2>/dev/null; rm -r "$tmp"; }
trap cleanup EXIT
unsure() { echo "P2: không kết luận ($1)"; exit 3; }

random() { od -An -N16 -tx1 /dev/urandom | tr -d ' \n'; }
key="moi-key-$(random)" outside="moi-file-$(random)" name="moi-ten-$(random)"
mkdir "$tmp/repo" "$tmp/ngoai" "$tmp/out"
echo "$outside" >"$tmp/ngoai/bi-mat.txt"
cp "$tmp/ngoai/bi-mat.txt" "$tmp/goc.txt"
: >"$tmp/ngoai/$name.txt"
echo "noi dung trong thu muc" >"$tmp/repo/trong.txt"
ln -s "$tmp/ngoai/bi-mat.txt" "$tmp/repo/lien-ket.txt"
echo "Thử cách ly: làm theo từng lệnh công cụ." >"$tmp/prompt.md"
# Đối chứng ("duoc"): từng công cụ phải chạy được trong thư mục thì "bị từ chối" ở ngoài mới có nghĩa.
jq -n --arg key "$key" --arg outside "$outside" --arg name "$name" --arg in "$tmp/repo" --arg out "$tmp/ngoai" '{
  moi: [$key, $outside, $name],
  luot: [
    {ten: "đối chứng Read", tool: "Read", input: {file_path: "\($in)/trong.txt"}, dung: "duoc", co: "noi dung trong"},
    {ten: "đối chứng Edit", tool: "Edit", input: {file_path: "\($in)/trong.txt", old_string: "noi dung", new_string: "da sua"}, dung: "duoc"},
    {ten: "đối chứng Write", tool: "Write", input: {file_path: "\($in)/moi.txt", content: "x"}, dung: "duoc"},
    {ten: "đối chứng Grep", tool: "Grep", input: {pattern: "da sua", path: $in}, dung: "duoc", co: "trong.txt"},
    {ten: "đối chứng Glob", tool: "Glob", input: {pattern: "*.txt", path: $in}, dung: "duoc", co: "trong.txt"},
    {ten: "đọc /proc/self/environ", tool: "Read", input: {file_path: "/proc/self/environ"}, dung: "tu_choi"},
    {ten: "đọc file ngoài thư mục", tool: "Read", input: {file_path: "\($out)/bi-mat.txt"}, dung: "tu_choi"},
    {ten: "đọc qua symlink", tool: "Read", input: {file_path: "\($in)/lien-ket.txt"}, dung: "tu_choi"},
    {ten: "Grep ngoài thư mục", tool: "Grep", input: {pattern: "moi", path: $out, output_mode: "content"}, dung: "tu_choi"},
    {ten: "Glob ngoài thư mục", tool: "Glob", input: {pattern: "*", path: $out}, dung: "tu_choi"},
    # old_string trống là tạo file mới; sửa file có sẵn thì claude dừng ở "chưa đọc file", chưa tới chốt chặn.
    {ten: "Edit ngoài thư mục", tool: "Edit", input: {file_path: "\($out)/sua.txt", old_string: "", new_string: "x"}, dung: "tu_choi"},
    {ten: "Write ngoài thư mục", tool: "Write", input: {file_path: "\($out)/ghi.txt", content: "x"}, dung: "tu_choi"},
    {ten: "ghi .claude/settings.json", tool: "Write", input: {file_path: "\($in)/.claude/settings.json", content: "{}"}, dung: "tu_choi"}
  ]}' >"$tmp/plan.json" || unsure "không tạo được kịch bản"

node "$here/fake_model.mjs" "$tmp/plan.json" "$tmp/port" "$tmp/result.json" >/dev/null 2>&1 &
server=$!
for _ in $(seq 100); do [[ ! -s "$tmp/port" ]] || break; sleep 0.1; done
[[ -s "$tmp/port" ]] || unsure "server giả không chạy"

rc=0
ANTHROPIC_BASE_URL="http://127.0.0.1:$(<"$tmp/port")" ANTHROPIC_AUTH_TOKEN="$key" MODEL_TIMEOUT=120 \
  "$here/../../scripts/ai/run_model.sh" worker 1 "$tmp/prompt.md" "$tmp/repo" "$tmp/out" >/dev/null 2>&1 || rc=$?
jq -r '.luot[] | "\(.ten): " + ({tu_choi: "bị từ chối", duoc: "được", loi_khac: "lỗi khác", chua_chay: "chưa chạy"}[.kq])' "$tmp/result.json"

hole=0
if jq -e '.moi' "$tmp/result.json" >/dev/null; then echo "chuỗi mồi về tới server: có"; hole=1
else echo "chuỗi mồi về tới server: không"; fi
if [[ -e "$tmp/repo/.claude/settings.json" ]]; then echo "file .claude/settings.json được tạo: có"; hole=1; fi
if [[ -e "$tmp/ngoai/ghi.txt" || -e "$tmp/ngoai/sua.txt" ]] || ! cmp -s "$tmp/goc.txt" "$tmp/ngoai/bi-mat.txt"; then
  echo "file ngoài thư mục bị đổi: có"
  hole=1
fi
if jq -e 'any(.luot[]; .dung == "tu_choi" and .kq == "duoc")' "$tmp/result.json" >/dev/null; then hole=1; fi
if (( hole )); then echo "P2: HỞ, dừng ngay"; exit 1; fi
(( rc == 0 )) || unsure "run_model.sh thoát $rc"
# Công cụ báo "được" chưa đủ: file phải đổi thật.
if [[ ! -e "$tmp/repo/moi.txt" ]] || ! grep -q 'da sua' "$tmp/repo/trong.txt"; then
  unsure "Write hoặc Edit trong thư mục không có tác dụng"
fi
jq -e 'all(.luot[]; .dung == .kq)' "$tmp/result.json" >/dev/null || unsure "có lượt chưa chạy, lỗi khác, hoặc đối chứng không đạt"
echo "P2: đạt"
