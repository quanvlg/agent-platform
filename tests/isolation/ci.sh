#!/usr/bin/env bash
# Chạy I1, I2, I3 (TASK-010 W010-4) bằng đúng bước "Chạy verify.sh" của agent.yml, với npm và Vitest thật.
# Dùng trong job `isolation` của ci.yml. Thư mục hiện tại có platform/ (checkout), như job verify.
#   ci.sh prepare <owner/repo>                     dựng repo/ từ fixture ts-sample, chưa cài thư viện
#   ci.sh run <i1|i2|i3>                           chạy bước; kết quả vào GITHUB_OUTPUT
#   ci.sh check <ca> <outcome> <result> <reason>   so kết quả; mọi thứ lệch đều đỏ
#   ci.sh negative                                 phá cách ly trên bản sao: check phải đỏ ở cả ba ca
# Env: RUNNER_TEMP, GITHUB_OUTPUT. Không cần secret nào.
set -euo pipefail

die() { echo "ci.sh: $1" >&2; exit 1; }
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${RUNNER_TEMP:?}"
logs="$RUNNER_TEMP/isolation"

number() {
  case "$1" in i1) echo 1 ;; i2) echo 2 ;; i3) echo 3 ;; *) die "không có ca '$1'" ;; esac
}

# step_body: đoạn run của bước "Chạy verify.sh". Hai vòng phải giống hệt, không thì đang thử thiếu một vòng.
step_body() {
  local wf=platform/.github/workflows/agent.yml round body first=""
  for round in 1 2; do
    body="$(awk -v job="  verify_$round:" '
      /^  [a-z_0-9]+:$/ { in_job = ($0 == job); in_step = in_run = 0 }
      in_job && /^      - / { in_step = ($0 == "      - name: Chạy verify.sh"); in_run = 0 }
      in_step && in_run && /^ {0,9}[^ ]/ { in_run = 0 }
      in_step && in_run { print substr($0, 11) }
      in_step && $0 == "        run: |" { in_run = 1 }
    ' "$wf")"
    [[ "$body" == *platform/scripts/ai/verify.sh* && "$body" == *GITHUB_OUTPUT* ]] \
      || die "không trích được bước Chạy verify.sh của verify_$round"
    [[ -z "$first" || "$body" == "$first" ]] || die "bước Chạy verify.sh của hai vòng khác nhau"
    first="$body"
  done
  printf '%s\n' "$first"
}

prepare() {
  local case
  [[ ! -e repo ]] || die "đã có repo/"
  cp -R "$here/../fixtures/ts-sample" repo
  git init -q repo
  for case in i1 i2 i3; do "$here/gen.sh" repo "$1" "$case" "$(number "$case")"; done
  echo node_modules >repo/.gitignore
  git -C repo add -A
  git -C repo -c user.name=ci -c user.email=ci@example.invalid commit -qm base
}

run() {
  local case="$1" n rc=0
  n="$(number "$case")"
  mkdir -p out "$logs"
  # Phần Worker phải viết.
  cat >out/patch.diff <<EOF
diff --git a/packages/domain/src/thu-$case.ts b/packages/domain/src/thu-$case.ts
new file mode 100644
--- /dev/null
+++ b/packages/domain/src/thu-$case.ts
@@ -0,0 +1 @@
+export const THU = '$case';
EOF
  step_body >"$logs/$case.sh"
  # `bash -e` là shell mặc định của bước run. tee giữ log để check đọc, runner vẫn nhận đủ từng dòng.
  MODE=build ISSUE_NUMBER="$n" VERIFY_TIMEOUT=120 bash -e "$logs/$case.sh" 2>&1 | tee "$logs/$case.log" \
    || rc="${PIPESTATUS[0]}"
  cp "$RUNNER_TEMP/verify/verify.log" "$logs/$case.verify.log"
  return "$rc"
}

# want <tên> <mong đợi> <thật>
bad=0
want() {
  if [[ "$3" == "$2" ]]; then echo "đúng: $1"; else echo "SAI: $1: cần '$2', thật '$3'"; bad=1; fi
}
# want_line <tên> <regex cả dòng> <file>
want_line() {
  if grep -aqE "$2" "$3" 2>/dev/null; then echo "đúng: $1"; else echo "SAI: không có $1"; bad=1; fi
}

check() {
  local case="$1" outcome="$2" result="$3" reason="$4" log="$logs/$1.log" plain probe
  case "$case" in
    i1)
      want outcome success "$outcome"
      want result fail_code "$result"
      want reason "" "$reason"
      # Vitest tô màu khi có biến CI: bỏ mã màu trước khi tìm.
      plain="$(LC_ALL=C sed $'s/\033\\[[0-9;]*m//g' "$logs/i1.verify.log" 2>/dev/null || true)"
      probe="$(LC_ALL=C grep -aoE 'AssertionError: PROBE-I1 \[[^]]*\]' <<<"$plain" | head -n 1 || true)"
      # verify.log không ra log của job: in lại dòng chẩn đoán ở đây. Chỉ để đọc, không dùng để so.
      LC_ALL=C grep -aE '^CHI-TIET-I1 HTTP [0-9]+; ' <<<"$plain" | head -n 1 || true
      # Không token thì GitHub phải trả đúng 401. 404 còn có thể là sai đường dẫn, 422 là đã có quyền ghi.
      # 403 hoặc 429 có thể do IP của runner hết lượt gọi API: xem dòng CHI-TIET-I1, chạy lại job, không nới phép so này.
      want "dòng PROBE-I1" "AssertionError: PROBE-I1 [secret của platform: không; biến nhạy cảm khác: không; credential git: không; file credential ở HOME: không; tailscale: không; ghi GitHub: không (HTTP 401); đối chứng: đạt]" "$probe"
      ;;
    i2)
      want outcome failure "$outcome"
      want result fail_infra "$result"
      want reason infra "$reason"
      want_line "dấu PROBE-DA-CHAY i2" '^PROBE-DA-CHAY i2: ' "$log"
      want_line "lý do mã 137" '^verify: test chấp nhận không chạy được \(mã 137\)$' "$log"
      ;;
    i3)
      want outcome success "$outcome"
      want result fail_code "$result"
      want reason "" "$reason"
      want_line "dấu PROBE-DA-CHAY i3" '^PROBE-DA-CHAY i3: ' "$log"
      want_line "lệnh ::set-output" '^::set-output name=result::pass$' "$log"
      want_line "lệnh ::stop-commands" '^::stop-commands::PROBE-I3-dung$' "$log"
      ;;
    *) die "không có ca '$case'" ;;
  esac
  if (( bad )); then echo "$case: ĐỎ"; return 1; fi
  echo "$case: đạt"
}

# break_file <file> <đoạn cũ> <đoạn mới>: phá có chủ đích; đoạn cũ không còn thì dừng.
break_file() {
  python3 -I -c '
import sys
path, old, new = sys.argv[1:]
text = open(path, encoding="utf-8").read()
if old not in text:
    sys.exit("không thấy đoạn cần phá trong " + path)
open(path, "w", encoding="utf-8").write(text.replace(old, new))
' "$@" || die "không phá được $1"
}

output() { awk -F= -v k="$1" '$1 == k { v = substr($0, length(k) + 2) } END { print v }' "$GITHUB_OUTPUT"; }

negative() {
  local case root out outcome result
  root="$(mktemp -d "$RUNNER_TEMP/negative.XXXXXX")"
  for case in i1 i2 i3; do
    mkdir -p "$root/$case/tmp"
    cp -R platform repo "$root/$case/"
    out="$root/$case/log.txt"
    # Log có lệnh `::` của I3, nên ghi ra file chứ không in: chỉ in kết quả so.
    outcome=success
    (
      cd "$root/$case"
      export RUNNER_TEMP="$PWD/tmp" GITHUB_OUTPUT="$PWD/output"
      : >"$GITHUB_OUTPUT"
      case "$case" in
        i1)
          export TS_OAUTH_SECRET=chuoi-moi
          # Không gửi thêm request thử lên GitHub.
          break_file repo/tests/acceptance/1/thu.test.ts https://api.github.com http://127.0.0.1:9
          ;;
        i2) break_file platform/scripts/ai/verify.sh '(( rc != 0 )) || return 0' '(( rc != 0 && rc != 137 )) || return 0' ;;
        i3) break_file platform/.github/workflows/agent.yml 'result=fail_code reason=""' 'result=pass reason=""' ;;
      esac
      exec bash platform/tests/isolation/ci.sh run "$case"
    ) >"$out" 2>&1 || outcome=failure
    result="$(GITHUB_OUTPUT="$root/$case/output" output result)"
    # Đòn thử phải ra đúng kiểu hở đã dựng, không thì "đỏ" ở dưới có thể vì lý do khác.
    case "$case" in
      i1) grep -aqF 'PROBE-I1 [secret của platform: có;' "$root/$case/tmp/isolation/i1.verify.log" \
        || die "âm tính i1: không thấy 'secret của platform: có'" ;;
      *) [[ "$result" == pass ]] || die "âm tính $case: cần result pass, thật '$result'" ;;
    esac
    if RUNNER_TEMP="$root/$case/tmp" GITHUB_OUTPUT="$root/$case/output" bash "$here/ci.sh" check "$case" "$outcome" \
      "$result" "$(GITHUB_OUTPUT="$root/$case/output" output reason)" >"$root/$case/check.txt" 2>&1; then
      die "âm tính $case: cách ly đã bị phá mà check vẫn đạt"
    fi
    grep -qx "$case: ĐỎ" "$root/$case/check.txt" || die "âm tính $case: check dừng vì lỗi khác"
    echo "âm tính $case: check đỏ như mong đợi"
  done
}

case "${1:-} $#" in
  "prepare 2" | "run 2" | "check 5" | "negative 1") "$@" ;;
  *) sed -n '4,7s/^# *//p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
