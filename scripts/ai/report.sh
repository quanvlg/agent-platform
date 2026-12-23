#!/usr/bin/env bash
# In bảng Markdown bảy chỉ số của DESIGN_v2 "Đối soát và đo lường". Chỉ đọc file cục bộ.
# Dùng: report.sh <sổ-cái.jsonl>... <owner.csv>
#   0 đã in bảng | 1 dữ liệu sai (nêu số dòng, không chép nội dung) | 2 sai tham số
#
# CSV do Owner điền, mỗi issue một dòng, ô trống nghĩa là chưa biết:
#   issue,minutes_owner,minutes_self,manual_edit,merged,merged_at,reverted
#   phút: số không âm, tối đa hai chữ số thập phân; cờ: true/false
#   manual_edit  để trống khi PR code chưa được review; đã điền tức là đã review
#   merged_at    YYYY-MM-DD (tính từ cuối ngày UTC) hoặc YYYY-MM-DDTHH:MM:SSZ
#   reverted     PR có bị revert trong 14 ngày sau merge không
#
# Tổng issue là hợp của CSV và sổ cái, để issue thất bại chưa điền CSV không bị bỏ sót.
# "Xanh vòng đầu": lần build đầu tiên của issue thành công với rounds là 1. Không suy từ usage,
# vì usage có thể thiếu một vòng. Dòng cũ luôn ghi rounds: 0: build thành công mà rounds không phải số
# nguyên từ 1 trở lên thì là thiếu dữ liệu.
# Env: NOW (tuỳ chọn, giây epoch).
set -euo pipefail

usage() { echo "Dùng: report.sh <sổ-cái.jsonl>... <owner.csv>" >&2; exit 2; }
(( $# >= 2 )) || usage
now="${NOW:-$(date +%s)}"
[[ "$now" =~ ^[0-9]+$ ]] || { echo "NOW không hợp lệ" >&2; exit 2; }

args=()
n=0
for f in "$@"; do
  [[ -f "$f" && -r "$f" ]] || { echo "Không đọc được file: $f" >&2; usage; }
  n=$((n + 1))
  if (( n < $# )); then args+=(--rawfile "ledger_$n" "$f"); else args+=(--rawfile csv "$f"); fi
done

jq -nr --argjson now "$now" "${args[@]}" '
  def die($m): "::error::report: \($m)\n" | halt_error(1);
  def lines: split("\n") | to_entries | map({n: (.key + 1), s: (.value | rtrimstr("\r"))});

  # --- Sổ cái ---
  def ledger_rows:
    [ range(1; ($ARGS.named | length)) as $i
      | ($ARGS.named["ledger_\($i)"] // empty) | lines[] | select(.s | test("\\S")) | . as $l
      | (try ($l.s | fromjson) catch null)
      | if type == "object" then . else die("sổ cái dòng \($l.n) (file thứ \($i)) không phải JSON object") end
      | { ts: (.ts | if type == "number" then . else null end),
          task: (.task | if type == "number" then . elif type == "string" and test("^[0-9]+$") then tonumber else null end),
          mode, result,
          attempt: (.attempt // 1),
          run: (.run_id | if . == null then null else tostring end),
          tokens: (.tokens | if type == "number" and . >= 0 then . else null end),
          rounds: (.rounds | if type == "number" and . >= 1 and . == floor then . else null end) } ];

  # Giữ dòng đầu của mỗi (run_id, attempt); dòng không có run_id thì không so trùng được.
  def dedup:
    reduce .[] as $r ({seen: {}, rows: [], dup: 0};
      "\($r.run) \($r.attempt)" as $k
      | if $r.run != null and .seen[$k] then .dup += 1
        else .seen[$k] = true | .rows += [$r] end);

  # Thành công thì phải có attempt đã gọi model. Dòng 0 token mà không có attempt trước là do chỉ chạy
  # lại finalize sau khi attempt đó chết trước lúc ghi sổ: token bị thiếu, không phải 0.
  def lost_tokens:
    . as $all | map(. as $r
      | if .result == "success" and .tokens == 0 and ($all | any(.run == $r.run and .attempt < $r.attempt) | not)
        then .tokens = null else . end);

  # --- CSV ---
  def bool($where):
    if . == "" then null else ascii_downcase
    | if . == "true" then true elif . == "false" then false else die("\($where) phải là true, false hoặc trống") end end;
  # Phút giữ ở đơn vị 1/100 để cộng và so ngưỡng không lệch vì số thực.
  def minutes($where):
    if . == "" then null
    elif test("^[0-9]{1,6}(\\.[0-9]{1,2})?$") then tonumber * 100 | round
    else die("\($where) không phải số phút hợp lệ") end;
  def merged_at($where):
    if . == "" then null else
      (if test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$") then {iso: "\(.)T00:00:00Z", add: 86400}
       elif test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$") then {iso: ., add: 0}
       else die("\($where) sai định dạng ngày") end)
      | . as $d | (try ($d.iso | fromdateiso8601) catch null) as $t
      | if $t == null or ($t | todateiso8601) != $d.iso then die("\($where) không phải ngày có thật")
        # Nới một ngày: ngày theo giờ địa phương có thể đi trước UTC.
        elif $t > $now + 86400 then die("\($where) nằm trong tương lai")
        else $t + $d.add end end;

  def csv_rows:
    ($csv | ltrimstr("\ufeff") | lines) as $all
    | "issue,minutes_owner,minutes_self,manual_edit,merged,merged_at,reverted" as $head
    | if $all[0].s != $head then die("CSV dòng 1 phải là: \($head)") else . end
    | reduce ($all[1:][] | select(.s | test("\\S"))) as $l ({};
        "CSV dòng \($l.n)" as $w
        | ($l.s | split(",") | map(gsub("^\\s+|\\s+$"; ""))) as $c
        | if ($c | length) != 7 then die("\($w) phải có 7 cột") else . end
        | if ($c[0] | test("^[1-9][0-9]{0,9}$")) then . else die("\($w): issue không hợp lệ") end
        | if has($c[0]) then die("\($w): trùng issue") else . end
        | { owner: ($c[1] | minutes("\($w): minutes_owner")),
            self: ($c[2] | minutes("\($w): minutes_self")),
            manual: ($c[3] | bool("\($w): manual_edit")),
            merged: ($c[4] | bool("\($w): merged")),
            at: ($c[5] | merged_at("\($w): merged_at")),
            reverted: ($c[6] | bool("\($w): reverted")) } as $r
        | if $r.merged != true and ($r.at != null or $r.reverted == true)
          then die("\($w): có merged_at hoặc reverted nhưng merged không phải true") else . end
        | .[$c[0]] = $r);

  # --- Trình bày ---
  def num: . * 100 | round | . / 100 | tostring;
  def count(f): map(select(f)) | length;
  def miss($n; $unit): if $n > 0 then ["thiếu \($n) \($unit)"] else [] end;
  def cell($v; $notes): if ($notes | length) > 0 then "\($v) (\($notes | join(", ")))" else $v end;
  # Tổng của trường f; không dòng nào có số thì nói rõ thay vì in 0.
  def total(f; $unit): [.[] | f | numbers] | if length == 0 then "không có số liệu" else "\(add | num)\($unit)" end;
  def sum(f): [.[] | f | numbers] | add // 0;

  # num/den: số để tính. nn/dn: phần thiếu. note: ghi chú mẫu số, không phải thiếu.
  def metric($m):
    (($m.nn + $m.dn) | length > 0) as $missing
    | [ $m.name, cell($m.ntext; $m.nn), cell($m.dtext; $m.dn + ($m.note // [])),
        (if $m.den == 0 then "không có dữ liệu" elif $missing then "chưa tính được" else $m.value end),
        $m.target,
        (if $m.den == 0 or $missing then "Chưa đủ dữ liệu"
         elif $m.open then "Chưa đủ dữ liệu (\($m.open))"
         elif $m.ok then "Đạt" else "Không đạt" end) ]
    | "| \(join(" | ")) |";
  def pct($n; $d): if $d == 0 then "" else "\($n * 100 / $d | num)%" end;

  (ledger_rows | dedup) as $led | ($led.rows | lost_tokens) as $runs | csv_rows as $csvrows
  | ([$runs[].task | numbers | tostring] + ($csvrows | keys) | unique | sort_by(tonumber)
     | map(. as $id
       | ([$runs[] | select(.task == ($id | tonumber))]) as $mine
       | ([$mine[] | select(.mode != "plan")] | sort_by(.ts, .attempt)) as $builds
       | ($csvrows[$id] // {}) + {
           id: $id, runs: ($mine | length),
           # true, false, hoặc null khi sổ cái không đủ để kết luận.
           green: (if ($mine | length) == 0 or any($builds[]; .mode != "build" or .ts == null) then null
                   elif ($builds | length) == 0 or $builds[0].result != "success" then false
                   elif $builds[0].rounds == null then null
                   else $builds[0].rounds == 1 end) })) as $issues
  | ($issues | length) as $n
  | ($issues | map(select(.merged == true))) as $prs
  | ($issues | count(.merged == null)) as $unmerged
  | ($issues | map(select(.manual != null))) as $reviewed
  | ($prs | map(select(.at != null))) as $dated
  | ($dated | map(select(.at + 14 * 86400 <= $now))) as $ripe
  | (($dated | length) - ($ripe | length)) as $young
  | [$runs[] | select(.task == null and .mode != "plan")] as $orphans
  | ($issues | sum(.owner)) as $owner | ($issues | sum(.self)) as $self | ($runs | sum(.tokens)) as $tokens
  | ($issues | count(.green == true)) as $green
  | ($reviewed | count(.manual)) as $manual
  | ($ripe | count(.reverted == true)) as $reverted
  | "| Chỉ số | Tử số | Mẫu số | Giá trị | Ngưỡng | Kết quả |",
    "|---|---|---|---|---|---|",
    metric({name: "Hoàn thành", ntext: "\($prs | length)", nn: miss($unmerged; "issue"),
      den: $n, dtext: "\($n)", dn: [], value: pct($prs | length; $n),
      target: "≥ 8/10", ok: (($prs | length) * 10 >= 8 * $n)}),
    metric({name: "Xanh vòng đầu", ntext: "\($green)",
      nn: (miss($issues | count(.green == null); "issue") + miss($orphans | length; "dòng không có issue")),
      den: $n, dtext: "\($n)", dn: [], value: pct($green; $n),
      target: "≥ 6/10", ok: ($green * 10 >= 6 * $n)}),
    metric({name: "Sửa tay", ntext: "\($manual)", nn: [],
      den: ($reviewed | length), dtext: "\($reviewed | length)",
      # PR đã merge thì đã review; merged trống thì không biết có PR hay chưa.
      dn: miss($issues | count(.manual == null and .merged != false); "issue"),
      value: pct($manual; $reviewed | length),
      target: "≤ 30%", ok: ($manual * 10 <= 3 * ($reviewed | length))}),
    metric({name: "Thời gian Owner", ntext: ($issues | total(.owner | values / 100; " phút")),
      nn: miss($issues | count(.owner == null); "issue"),
      den: $n, dtext: "\($n)", dn: [], value: (if $n == 0 then "" else "\($owner / 100 / $n | num) phút" end),
      target: "≤ 15 phút mỗi issue", ok: ($owner <= 1500 * $n)}),
    metric({name: "Tiết kiệm", ntext: ($issues | total(.owner | values / 100; " phút")),
      nn: miss($issues | count(.owner == null); "issue"),
      den: $self, dtext: ($issues | total(.self | values / 100; " phút")),
      dn: miss($issues | count(.self == null); "issue"),
      value: pct($self - $owner; $self), target: "≥ 30%", ok: (($self - $owner) * 10 >= 3 * $self)}),
    metric({name: "Token mỗi PR merge", ntext: ($runs | total(.tokens; "")),
      nn: (miss($runs | count(.tokens == null); "dòng") + miss($issues | count(.runs == 0); "issue")),
      den: ($prs | length), dtext: "\($prs | length)", dn: miss($unmerged; "issue"),
      value: (if ($prs | length) == 0 then "" else $tokens / ($prs | length) | num end),
      target: "Ghi làm mốc, đợt sau không tăng", open: "chưa có mốc so sánh"}),
    metric({name: "Revert 14 ngày", ntext: "\($reverted)", nn: miss($ripe | count(.reverted == null); "issue"),
      den: ($ripe | length), dtext: "\($ripe | length)",
      dn: miss($unmerged + ($prs | length) - ($dated | length); "issue"),
      note: (if $young > 0 then ["còn \($young) PR chưa đủ 14 ngày"] else [] end),
      value: pct($reverted; $ripe | length),
      target: "Báo cả tử số và mẫu số", open: "DESIGN không đặt ngưỡng"}),
    "",
    "- Số issue: \($n) (\($issues | count(has("merged") | not)) chưa có trong CSV, \($issues | count(.runs == 0)) chưa có trong sổ cái).",
    "- Số lần chạy: \($runs | length) (\($runs | count(.result != "success")) không thành công); bỏ \($led.dup) dòng trùng."
'
