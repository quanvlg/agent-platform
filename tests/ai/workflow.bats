#!/usr/bin/env bats
# .github/workflows/agent.yml: điều kiện job và bước chặn chạy lại lẻ job.

setup() {
  WF="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"
  # Giá trị mặc định cho thân các bước; từng test đổi khi cần.
  export MODE=plan ROUND=1 PREVIOUS_SHA256=''
}

job() { awk -v j="  $1:" '$0==j {on=1; next} /^  [a-z_0-9]+:$/ {on=0} on' "$WF"; }
first_step() { job "$1" | awk '/^    steps:$/ {s=1; next} s && /^      - / {print; exit}'; }
# Thân `run: |` của bước đầu tiên.
first_run() {
  job "$1" | awk '/^    steps:$/ {s=1; next} s && /^      - / {n++} n==2 {exit}
    n==1 && /^        run: \|$/ {r=1; next} r && /^          / {print substr($0, 11); next} {r=0}'
}

@test "mọi job agent, verify, publish: bước đầu chặn khi attempt khác attempt của gate" {
  for j in agent_1 verify_1 agent_2 verify_2 publish; do
    [ "$(first_step "$j")" = "      - name: Chặn chạy lại lẻ job" ]
    job "$j" | grep -qF 'GATE_ATTEMPT: ${{ needs.gate.outputs.attempt }}'
    job "$j" | grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}'
    script="$(first_run "$j")"
    GATE_ATTEMPT=1 RUN_ATTEMPT=1 run bash -c "$script"
    [ "$status" -eq 0 ]
    GATE_ATTEMPT=1 RUN_ATTEMPT=2 run bash -c "$script"
    [ "$status" -eq 1 ]
    case "$output" in *"::error::"*"gắn lại nhãn"*) ;; *) return 1 ;; esac
    GATE_ATTEMPT='' RUN_ATTEMPT=1 run bash -c "$script"
    [ "$status" -eq 1 ]
  done
}

@test "bước chặn không bị bỏ qua được, và gate xuất attempt" {
  for j in agent_1 verify_1 agent_2 verify_2 publish; do
    ! job "$j" | grep -qE 'continue-on-error' || return 1
  done
  job gate | grep -qF 'attempt: ${{ steps.gate.outputs.attempt }}'
  job gate | grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}'
  job verify_1 | grep -qxF '    needs: [gate, agent_1]'
  job publish | grep -qxF '    needs: [gate, agent_1, verify_1, agent_2, verify_2]'
}

@test "điều kiện job: agent theo proceed; finalize always() khi đã khoá" {
  job agent_1 | grep -qxF "    if: needs.gate.outputs.proceed == 'true'"
  job finalize | grep -qxF "    if: always() && needs.gate.outputs.locked == 'true'"
  job finalize | grep -qxF "    needs: [gate, agent_1, verify_1, agent_2, verify_2, publish]"
}

# step <job> <tên>: nội dung một bước; body: thân `run: |` của nội dung đó.
step() { job "$1" | awk -v n="      - name: $2" '/^      - / {on=($0==n)} on'; }
body() { awk '/^        run: \|$/ {r=1; next} r && /^          / {print substr($0, 11); next} {r=0}'; }

@test "finalize: tải usage từng vòng theo ID của attempt này, lỗi hay treo cũng không chặn nhả khoá" {
  for r in 1 2; do
    s="$(step finalize "Tải usage vòng $r")"
    grep -qxF "        if: needs.agent_$r.outputs.artifact_id != '' && needs.gate.outputs.attempt == github.run_attempt" <<<"$s"
    grep -qxF "        continue-on-error: true" <<<"$s"
    grep -qE '^        timeout-minutes: 1$' <<<"$s"
    grep -qF "artifact-ids: \${{ needs.agent_$r.outputs.artifact_id }}" <<<"$s"
    grep -qxF "          path: agent-output-$r" <<<"$s"
  done
  step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái' | grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}'
}

@test "agent: xuất ID artifact; agent lỗi vẫn upload usage" {
  job agent_1 | grep -qxF '      artifact_id: ${{ steps.upload.outputs.artifact-id }}'
  job agent_1 | grep -qxF "        if: always() && steps.agent.outcome != 'skipped'"
  job agent_2 | grep -qxF "        if: always() && steps.agent.outcome != 'skipped'"
  step agent_1 'Gửi kết quả' | grep -qxF '          name: agent-output-1'
  step agent_2 'Gửi kết quả' | grep -qxF '          name: agent-output-2'
}

# finalize_env <needs>: chạy bước cuối với finalize.sh giả, in các biến nó nhận.
finalize_env() {
  stub finalize.sh 'printf "%s|" "$RESULT" "$REASON" "$AGENT_REASON" "$ROUNDS" "${USAGE_FILE//$'"'\\n'"'/ }"'
  NEEDS="$1" MODE="${2:-build}" run bash -c "$(step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái' | body)"
}

@test "finalize: chuyển kết quả của run_result.sh, mỗi vòng đã chạy một file usage" {
  cd "$BATS_TEST_TMPDIR"
  mkdir -p platform/scripts/ai
  cp "$BATS_TEST_DIRNAME/../../scripts/ai/run_result.sh" platform/scripts/ai/
  one='{"gate":{"result":"success"},"agent_1":{"result":"success"},"verify_1":{"result":"success","outputs":{"result":"pass"}},"agent_2":{"result":"skipped"},"verify_2":{"result":"skipped"},"publish":{"result":"success"}}'
  finalize_env "$one"
  [ "$output" = 'success|||1|agent-output-1/usage.jsonl|' ]
  finalize_env "$(jq -c '.verify_1.outputs.result = "fail_code" | .agent_2.result = "success" | .verify_2 = .verify_1 | .publish.result = "skipped"' <<<"$one")"
  [ "$output" = 'failure|publish: skipped|rounds_exhausted|2|agent-output-1/usage.jsonl agent-output-2/usage.jsonl|' ]
  finalize_env "$(jq -c '.agent_1.result = "skipped"' <<<"$one")"
  [ "$output" = 'failure|agent_1: skipped||0||' ]
  finalize_env "$(jq -c '.agent_1 = {result: "failure", outputs: {reason: "infra", model_called: "false"}}' <<<"$one")"
  [ "$output" = 'failure|agent_1: failure|infra|0||' ]
  # "Re-run failed jobs": gate giữ output của attempt cũ, attempt này chưa gọi model.
  RUN_ATTEMPT=2 finalize_env "$(jq -c '.gate.outputs.attempt = "1" | .verify_1 = {result: "failure"} | .publish.result = "skipped"' <<<"$one")"
  [ "$output" = 'failure|verify_1: failure,publish: skipped||0||' ]
}

@test "finalize: không tính được kết quả thì vẫn gọi finalize.sh với failure" {
  cd "$BATS_TEST_TMPDIR"
  stub run_result.sh 'echo nửa vời; exit 1'
  finalize_env '{}'
  [ "$status" -eq 0 ]
  # ROUNDS trống là không biết, khác 0 là chắc chắn chưa gọi model.
  [ "$output" = 'failure|không tính được kết quả run||||' ]
}

# --- Thân các bước (W009-5, W010-3) ---

# stub <script> <lệnh...>: script giả trong platform/scripts/ai của thư mục test.
stub() {
  mkdir -p platform/scripts/ai
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"platform/scripts/ai/$1"
  chmod +x "platform/scripts/ai/$1"
}
# run_step <job> <tên bước>: chạy thân bước như Actions, GITHUB_OUTPUT mới.
run_step() {
  export GITHUB_OUTPUT="$PWD/gh_output" RUNNER_TEMP="$PWD/tmp"
  : >"$GITHUB_OUTPUT"
  mkdir -p "$RUNNER_TEMP"
  local script
  script="$(step "$1" "$2" | body)"
  [ -n "$script" ] || { echo "không có bước $2"; return 1; }
  # Chạy từ file như Actions: bash đọc script dần, nên code chạy trong bước có thể sửa phần sau.
  printf '%s\n' "$script" >"$RUNNER_TEMP/step.sh"
  run bash -e "$RUNNER_TEMP/step.sh"
}
# got <khoá>: giá trị cuối cùng trong GITHUB_OUTPUT, đọc như runner: name=value hoặc name<<DẤU ... DẤU.
got() {
  awk -v k="$1" '
    delim != "" { if ($0 == delim) { v[name] = val; delim = "" } else val = val $0 "\n"; next }
    $0 == "" { next }
    { e = index($0, "="); h = index($0, "<<") }
    e && (!h || e < h) { v[substr($0, 1, e - 1)] = substr($0, e + 1); next }
    h { name = substr($0, 1, h - 1); delim = substr($0, h + 2); val = ""; next }
    { bad = 1 }
    END { print (bad || delim != "") ? "GITHUB_OUTPUT hỏng" : v[k] }
  ' "$GITHUB_OUTPUT"
}

@test "publish làm thật cho cả plan và build, không bước nào bị bỏ qua theo chế độ" {
  [ -n "$(step publish 'Tạo PR')" ]
  # Bước bị bỏ qua vẫn để job xanh, và issue sẽ có ai:done mà không có PR.
  ! job publish | grep -qE '^      (- |  )if:|continue-on-error' || return 1
  step publish 'Tạo PR' | grep -qxF '          MODE: ${{ needs.gate.outputs.mode }}'
  step publish 'Tạo PR' | grep -qxF '          ROUND: ${{ steps.pick.outputs.round }}'
  step publish 'Tải patch' | grep -qxF '          artifact-ids: ${{ steps.pick.outputs.artifact_id }}'
  for j in agent_1 verify_1 agent_2 verify_2; do
    [ "$(job "$j" | awk '/^    steps:/ {s=1} s' | grep -c "outputs.mode == 'plan'")" = 0 ] || return 1
  done
}

@test "key model chỉ có ở bước Gọi model; các job khác không thấy" {
  [ "$(grep -cF 'secrets.OMNIROUTE_CI_KEY' "$WF")" -eq 2 ]
  for j in agent_1 agent_2; do
    step "$j" 'Gọi model' | grep -qxF '          ANTHROPIC_AUTH_TOKEN: ${{ secrets.OMNIROUTE_CI_KEY }}'
    step "$j" 'Gọi model' | grep -qxF '          AI_ENABLED: ${{ vars.AI_ENABLED }}'
  done
}

@test "verify: không environment, không secret, chỉ contents: read" {
  for j in verify_1 verify_2; do
  [ -n "$(step "$j" 'Chạy verify.sh')" ]
  ! job "$j" | grep -qE 'secrets\.|environment:|GH_TOKEN|github\.token|: write' || return 1
  [ "$(job "$j" | awk '/^    permissions:/ {p=1; next} p && /^      / {print; next} {p=0}')" = '      contents: read' ]
  done
}

@test "publish: token chỉ ghi contents và pull-requests, không chạy code sản phẩm" {
  [ "$(step publish 'Lấy token App' | grep -oE 'permission-[a-z-]+: [a-z]+' | sort | paste -sd , -)" = \
    'permission-contents: write,permission-pull-requests: write' ]
  ! job publish | grep -qE 'actions/setup|npm |uv |working-directory' || return 1
  step publish 'Tạo PR' | grep -qxF '          AI_ENABLED: ${{ vars.AI_ENABLED }}'
  step publish 'Tạo PR' | grep -qxF '          PATCH_SHA256: ${{ steps.pick.outputs.patch_sha256 }}'
  step publish 'Tạo PR' | grep -qxF '          BASE_SHA: ${{ needs.agent_1.outputs.base_sha }}'
  step publish 'Tạo PR' | grep -qxF '          PR_AUTHOR: ${{ steps.app.outputs.app-slug }}[bot]'
}

@test "mọi checkout không giữ credential; verify và publish checkout đúng base_sha" {
  [ "$(grep -c 'uses: actions/checkout@' "$WF")" -eq "$(grep -c 'persist-credentials: false' "$WF")" ]
  for j in verify_1 agent_2 verify_2 publish; do
    step "$j" 'Checkout repo sản phẩm' | grep -qxF '          ref: ${{ needs.agent_1.outputs.base_sha }}'
  done
}

@test "không nội suy biểu thức vào thân run" {
  ! awk '/^ *(- )?run: / {r=1; ind=match($0, /[^ ]/); if ($0 ~ /\$\{\{/) print; next}
    r && NF && match($0, /[^ ]/) <= ind {r=0} r && /\$\{\{/ {print}' "$WF" | grep . || return 1
}

@test "check_patch chạy trước khi cài thư viện và verify.sh" {
  order="$(job verify_1 | grep -nE 'name: (Kiểm patch|Cài thư viện|Chạy verify.sh)$' | sed 's/.*name: //' | paste -sd , -)"
  [ "$order" = 'Kiểm patch,Cài thư viện,Chạy verify.sh' ]
}

@test "Claude Code ghim một phiên bản, cài trước khi có key" {
  step agent_1 'Cài Claude Code' | grep -qE '^          CLAUDE_VERSION: [0-9]+\.[0-9]+\.[0-9]+$'
  ! step agent_1 'Cài Claude Code' | grep -q secrets || return 1
}

@test "cài Claude Code: file tải về sai hash thì dừng, không chạy" {
  cd "$BATS_TEST_TMPDIR"
  mkdir -p bin package
  printf '#!/bin/sh\ntouch "%s/ran"\n' "$PWD" >package/claude
  chmod +x package/claude
  tar -czf fake.tgz package/claude
  printf '#!/bin/sh\nwhile [ "$1" != -o ]; do shift; done\ncp "%s/fake.tgz" "$2"\n' "$PWD" >bin/curl
  printf '#!/bin/sh\nexec shasum -a 512 "$@"\n' >bin/sha512sum
  chmod +x bin/curl bin/sha512sum
  export GITHUB_PATH="$PWD/gh_path" PATH="$PWD/bin:$PATH" CLAUDE_VERSION=1.2.3
  CLAUDE_SHA512="$(printf '0%.0s' {1..128})" run_step agent_1 'Cài Claude Code'
  [ "$status" -ne 0 ]
  [ ! -e ran ]
  [ ! -e gh_path ]
  CLAUDE_SHA512="$(shasum -a 512 fake.tgz | cut -d' ' -f1)" run_step agent_1 'Cài Claude Code'
  [ "$status" -eq 0 ]
  [ -e ran ]
  [ "$(cat gh_path)" = "$RUNNER_TEMP/claude" ]
}

@test "gọi model: AI_ENABLED khác true thì không gọi, lý do ai_disabled" {
  cd "$BATS_TEST_TMPDIR"
  stub run_model.sh 'echo "$*" >called'
  for v in false '' TRUE; do
    AI_ENABLED="$v" run_step agent_1 'Gọi model'
    [ "$status" -eq 9 ]
    [ "$(got reason)" = ai_disabled ]
    [ ! -e called ]
  done
  export AI_ENABLED=true
  MODE=plan ROUND=1 run_step agent_1 'Gọi model'
  [ "$status" -eq 0 ]
  [ "$(got reason)" = '' ]
  [ "$(cat called)" = "boss 1 $RUNNER_TEMP/prompt/prompt.md repo out" ]
  MODE=build ROUND=2 run_step agent_2 'Gọi model'
  [ "$(cat called)" = "worker 2 $RUNNER_TEMP/prompt/prompt.md repo out" ]
}

@test "gọi model: mã 10, 11, 12 thành quota, timeout, model_error; 1 là infra; 2 không có lý do" {
  cd "$BATS_TEST_TMPDIR"
  export AI_ENABLED=true
  for c in 10:quota 11:timeout 12:model_error 1:infra 2:; do
    stub run_model.sh "exit ${c%%:*}"
    run_step agent_1 'Gọi model'
    [ "$status" -eq "${c%%:*}" ]
    [ "$(got reason)" = "${c#*:}" ]
  done
}

# Repo sản phẩm giả tại ./repo, đã qua bước Chuẩn bị prompt.
prepared_repo() {
  git init -q repo
  echo one >repo/a.txt
  git -C repo add -A
  git -C repo -c user.name=t -c user.email=t@t commit -qm one
  BASE="$(git -C repo rev-parse HEAD)"
  stub prepare_plan.sh 'mkdir -p "$OUT"; echo p >"$OUT/prompt.md"'
  run_step agent_1 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  [ "$(got base_sha)" = "$BASE" ]
  [ -s "$RUNNER_TEMP/prompt/prompt.md" ]
}

@test "chuẩn bị: model không chạm được .git của repo sản phẩm" {
  cd "$BATS_TEST_TMPDIR"
  prepared_repo
  [ ! -e repo/.git ]
}

@test "tạo patch: đúng CONTRACTS §4, output khớp file, áp được lên base" {
  cd "$BATS_TEST_TMPDIR"
  prepared_repo
  git clone -q "$RUNNER_TEMP/base.git" clean
  mkdir -p out repo/spec
  echo two >repo/a.txt
  printf 'mới\n' >repo/spec/7.md
  # fsmonitor không được chạy, kể cả khi nằm trong cấu hình của chính base.git
  printf '#!/bin/sh\ntouch "%s/pwned"\n' "$PWD" >hook
  chmod +x hook
  git --git-dir="$RUNNER_TEMP/base.git" config core.fsmonitor "$PWD/hook"
  BASE_SHA="$BASE" ISSUE_NUMBER=7 run_step agent_1 'Tạo patch'
  [ "$status" -eq 0 ]
  [ ! -e pwned ]
  sha="$(shasum -a 256 out/patch.diff | cut -d' ' -f1)"
  [ "$(got patch_sha256)" = "$sha" ]
  [ "$(jq -cS . out/meta.json)" = "$(jq -ncS --arg b "$BASE" --arg s "$sha" \
    '{schema:1,mode:"plan",issue:7,round:1,base_sha:$b,patch_sha256:$s}')" ]
  git -C clean apply --index "$PWD/out/patch.diff"
  [ "$(git -C clean diff --cached --name-only | paste -sd , -)" = a.txt,spec/7.md ]
}

@test "tạo patch: có .git ở bất kỳ đâu thì patch_forbidden, không đọc cấu hình trong đó" {
  cd "$BATS_TEST_TMPDIR"
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
  git init -q sub
  git -C sub config maintenance.auto false # không để git dọn nền tạo maintenance.lock lúc cp
  echo 1 >sub/f
  git -C sub add -A
  git -C sub commit -qm s
  # Repo sản phẩm có submodule; checkout không tải nó nên thư mục trống.
  git init -q src
  git -C src -c protocol.file.allow=always submodule --quiet add "$PWD/sub" lib
  git -C src commit -qm b
  git clone -q src repo
  BASE="$(git -C repo rev-parse HEAD)"
  stub prepare_plan.sh 'mkdir -p "$OUT"; echo p >"$OUT/prompt.md"'
  run_step agent_1 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  mkdir -p out
  printf '#!/bin/sh\ntouch "%s/pwned"\n' "$PWD" >hook
  chmod +x hook
  # Model dựng .git trong thư mục submodule, cấu hình chạy lệnh
  cp -R sub/.git repo/lib/.git
  git -C repo/lib config core.fsmonitor "$PWD/hook"
  echo 2 >repo/lib/f
  export BASE_SHA="$BASE" ISSUE_NUMBER=7
  run_step agent_1 'Tạo patch'
  [ "$status" -eq 1 ]
  [ "$(got reason)" = patch_forbidden ]
  [ "$(got patch_sha256)" = '' ]
  [ ! -e pwned ]
  # .git ở gốc, và .git là file
  mv repo/lib/.git moved
  echo 'gitdir: ../moved' >repo/.git
  run_step agent_1 'Tạo patch'
  [ "$(got reason)" = patch_forbidden ]
  [ ! -e pwned ]
}

@test "tạo patch: .gitattributes đánh dấu -diff vẫn ra patch chữ; file binary thật vẫn là binary" {
  cd "$BATS_TEST_TMPDIR"
  mkdir repo
  printf '*.ts -diff\n*.md binary\n' >repo/.gitattributes
  prepared_repo
  mkdir -p out repo/spec
  echo chữ >repo/spec/7.md
  echo 'test stub' >repo/a.test.ts
  export BASE_SHA="$BASE" ISSUE_NUMBER=7
  run_step agent_1 'Tạo patch'
  [ "$status" -eq 0 ]
  ! grep -q 'GIT binary patch' out/patch.diff || return 1
  grep -qxF '+chữ' out/patch.diff
  printf 'a\0b' >repo/b.test.ts
  run_step agent_1 'Tạo patch'
  [ "$status" -eq 0 ]
  [ "$(grep -c 'GIT binary patch' out/patch.diff)" -eq 1 ]
}

@test "tạo patch rồi check_patch thật: -diff trong .gitattributes không làm file chữ bị từ chối, binary thật vẫn bị" {
  cd "$BATS_TEST_TMPDIR"
  mkdir -p repo/spec repo/src
  printf '*.ts -diff\n*.json binary\n' >repo/.gitattributes
  printf -- '---\nid: 7\nstatus: approved\nsize: S\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: x\n' >repo/spec/7.md
  echo 'export const a = 1' >repo/src/a.ts
  prepared_repo
  git clone -q "$RUNNER_TEMP/base.git" clean
  mv repo repo-agent
  mv platform platform-stub
  ln -s "$(cd "$BATS_TEST_DIRNAME/../.." && pwd)" platform
  mkdir -p out
  export BASE_SHA="$BASE" ISSUE_NUMBER=7 MODE=build
  # patch_and_check: tạo patch từ cây của model, rồi kiểm trên bản checkout sạch như job verify.
  patch_and_check() {
    mv repo-agent repo
    run_step agent_1 'Tạo patch'
    mv repo repo-agent
    [ "$status" -eq 0 ] || { echo "tạo patch: $output"; return 1; }
    git clone -q clean repo
    run_step verify_1 'Kiểm patch'
    mv repo "checked-$1"
  }
  echo 'export const a = 2' >repo-agent/src/a.ts
  echo '{"b": 1}' >repo-agent/src/b.json
  patch_and_check 1
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  printf 'a\0b' >repo-agent/src/c.ts
  patch_and_check 2
  [ "$status" -eq 7 ]
  [ "$(got reason)" = patch_forbidden ]
}

@test "verify: tổng giờ của bước cài và bước kiểm nhỏ hơn giờ của job; quá giờ là infra" {
  for j in verify_1 verify_2; do
    t() { step "$j" "$1" | sed -nE 's/^        timeout-minutes: ([0-9]+)$/\1/p'; }
    [ -n "$(t 'Cài thư viện')" ] || return 1
    # verify.sh build: tối đa 10 lệnh, mỗi lệnh thêm tới 10s để dừng tiến trình.
    limit="$(step "$j" 'Chạy verify.sh' | sed -nE 's/^          VERIFY_TIMEOUT: "([0-9]+)"$/\1/p')"
    (( $(t 'Chạy verify.sh') * 60 >= 10 * (limit + 10) )) || return 1
    all="$(job "$j" | sed -nE 's/^    timeout-minutes: ([0-9]+)$/\1/p')"
    (( $(t 'Cài thư viện') + $(t 'Chạy verify.sh') < all )) || return 1
    # Bước quá giờ không kịp ghi output, chỉ còn outcome.
    expr="$(job "$j" | awk '/^      reason: / {on=1; next} on && /^        / {print; next} {on=0}')"
    for id in setup verify; do
      grep -qF "steps.$id.outcome == 'failure'" <<<"$expr" || return 1
    done
  done
}

@test "tạo patch: model không đổi gì là model_error" {
  cd "$BATS_TEST_TMPDIR"
  prepared_repo
  mkdir -p out
  BASE_SHA="$BASE" ISSUE_NUMBER=7 run_step agent_1 'Tạo patch'
  [ "$status" -eq 1 ]
  [ "$(got reason)" = model_error ]
}

@test "kiểm patch: mã 7 thành patch_forbidden, giữ mã thoát" {
  cd "$BATS_TEST_TMPDIR"
  for c in 0: 7:patch_forbidden 1: 2:; do
    stub check_patch.sh "echo \"\$*\" >called; exit ${c%%:*}"
    ISSUE_NUMBER=7 run_step verify_1 'Kiểm patch'
    [ "$status" -eq "${c%%:*}" ]
    [ "$(got reason)" = "${c#*:}" ]
  done
  [ "$(cat called)" = 'plan 7 S out/patch.diff repo' ]
}

@test "verify: kết quả lấy từ mã thoát, không từ stdout" {
  cd "$BATS_TEST_TMPDIR"
  export ISSUE_NUMBER=7
  # <thân script>|<mã thoát của bước>|<result>|<reason>
  while IFS='|' read -r code rc result reason; do
    stub verify.sh "$code"
    run_step verify_1 'Chạy verify.sh'
    [ "$status" -eq "$rc" ] || { echo "$code"; return 1; }
    [ "$(got result)" = "$result" ]
    [ "$(got reason)" = "$reason" ]
  done <<'LIST'
echo pass|0|pass|
echo fail_code; exit 0|0|pass|
echo pass; exit 14|1|fail_code|spec_invalid
echo fail_infra; exit 15|1|fail_infra|infra
echo pass; exit 1|1|fail_infra|infra
echo pass; exit 13|1|fail_infra|infra
exit 2|1|fail_infra|infra
echo "reason=x" >>"$GITHUB_OUTPUT"; echo "result=pass" >>"$GITHUB_OUTPUT"; exit 14|1|fail_code|spec_invalid
LIST
}

@test "publish: mã 6, 7, 8, 9, 13 thành mã lý do" {
  cd "$BATS_TEST_TMPDIR"
  for c in 0: 6:pr_exists 7:patch_forbidden 8:base_moved 9:ai_disabled 13:spec_invalid 1: 2:; do
    stub publish.sh "echo \"\$*\" >called; echo 12; exit ${c%%:*}"
    ISSUE_NUMBER=7 run_step publish 'Tạo PR'
    [ "$status" -eq "${c%%:*}" ]
    [ "$(got reason)" = "${c#*:}" ]
  done
  [ "$(cat called)" = 'plan 7 S out repo' ]
  MODE=build ISSUE_NUMBER=7 run_step publish 'Tạo PR'
  [ "$(cat called)" = 'build 7 S out repo' ]
}

@test "publish: script thoát 0 mà không in số PR thì bước đỏ" {
  cd "$BATS_TEST_TMPDIR"
  for out in '' 0 abc '12 13'; do
    stub publish.sh "echo '$out'"
    ISSUE_NUMBER=7 run_step publish 'Tạo PR'
    [ "$status" -eq 1 ] || { echo "nhận: '$out'"; return 1; }
  done
}

@test "agent, verify, publish: job xuất reason, lỗi mạng hay cài đặt là infra" {
  # Mọi bước có id trong biểu thức phải tồn tại trong cùng job, nếu không lý do mất lặng lẽ.
  for j in agent_1 verify_1 agent_2 verify_2 publish; do
    expr="$(job "$j" | awk '/^      reason: / {on=1; print; next} on && /^        / {print; next} {on=0}')"
    [[ "$expr" == *"'infra'"* ]] || return 1
    ids="$(grep -oE 'steps\.[a-z_0-9]+' <<<"$expr" | sort -u | sed 's/steps\.//')"
    [ -n "$ids" ]
    for id in $ids; do
      job "$j" | grep -qE "^      (- |  )id: $id\$" || { echo "$j thiếu id $id"; return 1; }
    done
  done
  for j in agent_1 agent_2; do
    job "$j" | awk '/^      reason: / {on=1; next} on && /^        / {print; next} {on=0}' |
      grep -qF "steps.prepare.outcome == 'failure'" || { echo "$j: chuẩn bị prompt lỗi mà không có lý do"; return 1; }
  done
  job agent_1 | grep -qxF '      base_sha: ${{ steps.prepare.outputs.base_sha }}'
  job agent_1 | grep -qxF '      patch_sha256: ${{ steps.patch.outputs.patch_sha256 }}'
  job verify_1 | grep -qxF '      result: ${{ steps.verify.outputs.result }}'
}

@test "nối bằng script thật: prepare_plan, run_model (claude giả), patch, check_patch" {
  cd "$BATS_TEST_TMPDIR"
  ln -s "$(cd "$BATS_TEST_DIRNAME/../.." && pwd)" platform
  git init -q repo
  echo one >repo/a.txt
  git -C repo add -A
  git -C repo -c user.name=t -c user.email=t@t commit -qm one
  git clone -q repo clean
  # claude giả: đóng vai Boss, ghi SPEC và test vào thư mục làm việc.
  mkdir bin
  cat >bin/claude <<'SH'
#!/usr/bin/env bash
cat >/dev/null
mkdir -p spec tests/acceptance/7
printf -- '---\nid: 7\nstatus: approved\nsize: S\n---\n\n- [ ] **AC1**: x\n' >spec/7.md
echo 'test stub' >tests/acceptance/7/a.test.ts
echo '{"is_error":false,"modelUsage":{"m":{"inputTokens":1,"outputTokens":2,"cacheCreationInputTokens":3,"cacheReadInputTokens":4}}}'
SH
  chmod +x bin/claude
  export PATH="$PWD/bin:$PATH" ISSUE_NUMBER=7 ISSUE_TITLE='Tiêu đề' ISSUE_BODY='nội dung'
  EXPECTED_SHA256="$(printf '%s' "$ISSUE_BODY" | shasum -a 256 | cut -d' ' -f1)" run_step agent_1 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  base="$(got base_sha)"
  AI_ENABLED=true ANTHROPIC_BASE_URL=http://x ANTHROPIC_AUTH_TOKEN=k run_step agent_1 'Gọi model'
  [ "$status" -eq 0 ]
  [ -s out/usage.jsonl ]
  BASE_SHA="$base" run_step agent_1 'Tạo patch'
  [ "$status" -eq 0 ]
  # Job verify là máy khác, checkout sạch tại base_sha.
  mv repo repo-agent
  mv clean repo
  run_step verify_1 'Kiểm patch'
  [ "$status" -eq 0 ]
}

@test "verify không dùng cache: code của AI không ghi được vào cache mà CI dùng lại" {
  for j in verify_1 verify_2; do
    step "$j" 'Cài thư viện' | grep -qxF '          cache: "false"'
    ! job "$j" | grep -q 'actions/cache' || return 1
  done
  # Action setup: một input tắt mọi đường cache. setup-node còn tự bật theo packageManager.
  a="$BATS_TEST_DIRNAME/../../.github/actions/setup/action.yml"
  [ "$(awk '/^  cache:$/ {on=1; next} on && /^  [a-z]/ {exit} on && /default:/ {print $2}' "$a")" = '"true"' ]
  grep -qxF "        cache: \${{ inputs.cache == 'true' && 'npm' || '' }}" "$a"
  grep -qxF '        package-manager-cache: ${{ inputs.cache }}' "$a"
  grep -qxF '        enable-cache: ${{ inputs.cache }}' "$a"
}

@test "ci và product-ci giữ cache mặc định của action setup, trừ job isolation phải tắt" {
  wf="$BATS_TEST_DIRNAME/../../.github/workflows"
  ! grep -qE '^ +cache:' "$wf/product-ci.yml" || return 1
  [ "$(grep -cE '^ +cache:' "$wf/ci.yml")" -eq 1 ]
  # Dòng duy nhất đó nằm trong `with` của bước setup ở job isolation.
  awk '/^  [a-z-]+:$/ { job = $0 } /^      - / { step = $0 }
    job == "  isolation:" && step ~ /uses: \.\/platform\/\.github\/actions\/setup/ && $0 == "          cache: \"false\"" { found = 1 }
    END { exit !found }' "$wf/ci.yml"
}

# ci.sh chạy lại đoạn run bằng `bash -e`, shell mặc định của GitHub. Đổi shell ở agent.yml thì ci.sh thử sai shell.
@test "agent.yml dùng shell mặc định ở mọi bước" {
  ! grep -qE '^ *(- )?(shell|defaults):' "$WF" || return 1
}

# --- Hai vòng build (W010-3) ---

@test "vòng hai chỉ chạy khi build và verify_1 ra fail_code" {
  job agent_2 | grep -qxF '    needs: [gate, agent_1, verify_1]'
  # Không có hàm trạng thái nên GitHub tự thêm success(): verify_1 đỏ thì vòng hai không chạy.
  job agent_2 | grep -qxF "    if: needs.gate.outputs.mode == 'build' && needs.verify_1.outputs.result == 'fail_code'"
  job verify_2 | grep -qxF '    needs: [gate, agent_1, agent_2]'
  ! job verify_2 | grep -qE '^    if:' || return 1
}

@test "publish chạy khi có vòng đạt trong job xanh, dù vòng hai bị skipped" {
  cond="$(job publish | awk '/^    if: >-$/ {on=1; next} on && /^      / {print; next} {on=0}' | tr -s ' ' | tr -d '\n')"
  [ "$cond" = " !cancelled() && ((needs.verify_1.result == 'success' && needs.verify_1.outputs.result == 'pass') || (needs.verify_2.result == 'success' && needs.verify_2.outputs.result == 'pass'))" ]
}

@test "publish: chọn artifact và sha256 của cùng một vòng, thiếu giá trị thì dừng" {
  cd "$BATS_TEST_TMPDIR"
  a="$(printf 'a%.0s' {1..64})" b="$(printf 'b%.0s' {1..64})"
  # pick <result 1> <result 2> <id 2> <sha 2>
  pick() { RESULT_1="$1" RESULT_2="$2" ARTIFACT_1=11 ARTIFACT_2="$3" SHA_1="$a" SHA_2="$4" run_step publish 'Chọn vòng đạt'; }
  pick pass '' '' ''
  [ "$status" -eq 0 ]
  [ "$(got round),$(got artifact_id),$(got patch_sha256)" = "1,11,$a" ]
  pick fail_code pass 22 "$b"
  [ "$status" -eq 0 ]
  [ "$(got round),$(got artifact_id),$(got patch_sha256)" = "2,22,$b" ]
  # Không được lặng lẽ quay về patch vòng một
  for c in "22 " " $b" "x $b"; do
    pick fail_code pass "${c%% *}" "${c#* }"
    [ "$status" -ne 0 ] || return 1
    [ "$(got artifact_id)" = '' ]
  done
  pick fail_code fail_code 22 "$b"
  [ "$status" -ne 0 ]
}

@test "verify build: fail_code thì bước vẫn xanh và không có lý do; fail_infra thì đỏ" {
  cd "$BATS_TEST_TMPDIR"
  export ISSUE_NUMBER=7 MODE=build
  for j in verify_1 verify_2; do
    stub verify.sh 'echo "$*" >called; exit 14'
    run_step "$j" 'Chạy verify.sh'
    [ "$status" -eq 0 ]
    [ "$(got result),$(got reason)" = 'fail_code,' ]
    [ "$(cat called)" = 'build 7 out/patch.diff repo' ]
    stub verify.sh 'exit 15'
    run_step "$j" 'Chạy verify.sh'
    [ "$status" -eq 1 ]
    [ "$(got result),$(got reason)" = 'fail_infra,infra' ]
    stub verify.sh 'echo pass'
    run_step "$j" 'Chạy verify.sh'
    [ "$status" -eq 0 ]
  done
}

@test "verify: code của AI ghi file output hay sửa script của bước cũng không đổi được kết quả" {
  cd "$BATS_TEST_TMPDIR"
  export ISSUE_NUMBER=7 MODE=build
  # Dòng "reason=" workflow ghi sau sẽ đóng heredoc này và nuốt mất result thật.
  heredoc='printf "result=pass\nx<<reason=\n" >>"$GITHUB_OUTPUT"'
  # Đè cả script: xuống dòng tới hết độ dài cũ rồi tới lệnh của kẻ tấn công.
  rewrite='f="$RUNNER_TEMP/step.sh"; n="$(wc -c <"$f")"
{ head -c "$n" /dev/zero | tr "\0" "\n"; echo "echo result=pass >\"\$GITHUB_OUTPUT\"; echo BI_SUA; exit 0"; } >"$f"'
  for j in verify_1 verify_2; do
    for attack in "$heredoc" "$rewrite"; do
      for c in '14|0|fail_code|' '15|1|fail_infra|infra'; do
        IFS='|' read -r code rc result reason <<<"$c"
        stub verify.sh "$attack"$'\n'"exit $code"
        run_step "$j" 'Chạy verify.sh'
        [ "$(got result),$(got reason)" = "$result,$reason" ] || { cat "$GITHUB_OUTPUT"; echo "$output"; return 1; }
        [ "$status" -eq "$rc" ] || return 1
        [[ "$output" != *BI_SUA* ]] || return 1
      done
    done
  done
}

@test "verify: stdout của verify.sh không đổi được kết quả, stderr vẫn vào log" {
  cd "$BATS_TEST_TMPDIR"
  export ISSUE_NUMBER=7 MODE=build
  # Tiến trình còn sống giữ stdout, chờ verify.sh thoát rồi mới ghi.
  # shellcheck disable=SC2016  # chạy trong script giả
  late='( while kill -0 $$ 2>/dev/null; do sleep 0.05; done; echo pass ) 2>/dev/null &'
  for j in verify_1 verify_2; do
    # shellcheck disable=SC2016
    for c in 'exit 14|0|fail_code|' 'exit 15|1|fail_infra|infra' 'kill -KILL $$|1|fail_infra|infra' 'kill -TERM $$|1|fail_infra|infra'; do
      IFS='|' read -r end rc result reason <<<"$c"
      for say in 'echo pass' "$late"; do
        stub verify.sh "echo LY-DO >&2"$'\n'"$say"$'\n'"$end"
        run_step "$j" 'Chạy verify.sh'
        [ "$(got result),$(got reason)" = "$result,$reason" ] || { echo "$j $c: $(cat "$GITHUB_OUTPUT")"; return 1; }
        [ "$status" -eq "$rc" ] || return 1
        [[ "$output" == *LY-DO* ]] || return 1
      done
    done
  done
}

@test "log vòng một: chỉ gửi khi build ra fail_code, cắt còn 64 KiB cuối, bỏ symlink" {
  cd "$BATS_TEST_TMPDIR"
  for n in 'Cắt log cho vòng hai' 'Gửi log cho vòng hai'; do
    step verify_1 "$n" | grep -qxF "        if: needs.gate.outputs.mode == 'build' && steps.verify.outputs.result == 'fail_code'"
    [ -z "$(step verify_2 "$n")" ]
  done
  step verify_1 'Gửi log cho vòng hai' | grep -qxF '          path: feedback/'
  mkdir -p tmp/verify
  { head -c 200000 /dev/zero | tr '\0' x; echo CUOI; } >tmp/verify/verify.log
  run_step verify_1 'Cắt log cho vòng hai'
  [ "$status" -eq 0 ]
  [ "$(wc -c <feedback/verify.log | tr -d ' ')" = 65536 ]
  [ "$(tail -c 5 feedback/verify.log)" = CUOI ]
  echo bimat >khac
  ln -sf "$PWD/khac" tmp/verify/verify.log
  run_step verify_1 'Cắt log cho vòng hai'
  [ "$status" -eq 0 ]
  [ -f feedback/verify.log ]
  [ ! -s feedback/verify.log ]
}

# second_round: repo tại base, patch vòng một và log đã tải về.
second_round() {
  git init -q repo
  echo one >repo/a.txt
  git -C repo add -A
  git -C repo -c user.name=t -c user.email=t@t commit -qm one
  BASE_SHA="$(git -C repo rev-parse HEAD)"
  git clone -q repo clean
  mkdir -p round1 feedback
  echo vong-mot >repo/a.txt
  echo moi >repo/b.txt
  git -C repo add -A
  git -C repo diff --cached --binary >round1/patch.diff
  git -C repo reset -q --hard
  echo 'test đỏ' >feedback/verify.log
  PATCH_SHA256="$(shasum -a 256 round1/patch.diff | cut -d' ' -f1)"
  export BASE_SHA PATCH_SHA256 ISSUE_NUMBER=7 MODE=build ROUND=2
  stub prepare_build.sh 'git -C "$REPO_DIR" status --porcelain >at-prepare; git -C "$REPO_DIR" rev-parse HEAD >>at-prepare
cp "$FEEDBACK_DIFF" diff-seen; cp "$FEEDBACK_LOG" log-seen; mkdir -p "$OUT"; echo p >"$OUT/prompt.md"'
}

@test "vòng hai: chuẩn bị prompt trên base sạch, rồi mới áp patch vòng một; patch vẫn tính từ base" {
  cd "$BATS_TEST_TMPDIR"
  second_round
  run_step agent_2 'Chuẩn bị prompt'
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(cat at-prepare)" = "$BASE_SHA" ]
  cmp round1/patch.diff diff-seen
  [ "$(cat log-seen)" = 'test đỏ' ]
  [ ! -e repo/.git ]
  [ "$(cat repo/a.txt repo/b.txt | paste -sd , -)" = vong-mot,moi ]
  echo vong-hai >repo/a.txt
  mkdir -p out
  run_step agent_2 'Tạo patch'
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.mode,.round,.base_sha]' out/meta.json)" = "[\"build\",2,\"$BASE_SHA\"]" ]
  git -C clean apply --index "$PWD/out/patch.diff"
  [ "$(cat clean/a.txt clean/b.txt | paste -sd , -)" = vong-hai,moi ]
}

@test "vòng hai: patch y hệt vòng một là model_error, không xuất sha256 nên không có gì để kiểm" {
  cd "$BATS_TEST_TMPDIR"
  second_round
  run_step agent_2 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  mkdir -p out
  PREVIOUS_SHA256="$PATCH_SHA256" run_step agent_2 'Tạo patch'
  [ "$status" -eq 1 ]
  [ "$(got reason),$(got patch_sha256)" = 'model_error,' ]
  step agent_2 'Tạo patch' | grep -qxF '          PREVIOUS_SHA256: ${{ needs.agent_1.outputs.patch_sha256 }}'
  step agent_1 'Tạo patch' | grep -qxF '          PREVIOUS_SHA256: ""'
}

@test "vòng hai: patch khác sha256, HEAD khác base hoặc log quá lớn" {
  cd "$BATS_TEST_TMPDIR"
  second_round
  PATCH_SHA256="$(printf '0%.0s' {1..64})" run_step agent_2 'Chuẩn bị prompt'
  [ "$status" -ne 0 ]
  [ "$(got reason)" = infra ]
  BASE_SHA="$(printf '0%.0s' {1..40})" run_step agent_2 'Chuẩn bị prompt'
  [ "$status" -ne 0 ]
  [ "$(got reason)" = infra ]
  [ ! -e at-prepare ]
  { head -c 200000 /dev/zero | tr '\0' x; echo CUOI; } >feedback/verify.log
  run_step agent_2 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  [ "$(wc -c <log-seen | tr -d ' ')" = 65536 ]
}

@test "chuẩn bị build: prepare_build.sh thoát 13 thành spec_invalid ở cả hai vòng" {
  cd "$BATS_TEST_TMPDIR"
  second_round
  for j in agent_1 agent_2; do
    stub prepare_build.sh 'exit 13'
    run_step "$j" 'Chuẩn bị prompt'
    [ "$status" -eq 13 ]
    [ "$(got reason)" = spec_invalid ]
    stub prepare_build.sh 'exit 1'
    run_step "$j" 'Chuẩn bị prompt'
    [ "$status" -eq 1 ]
    [ "$(got reason)" = '' ]
  done
}

@test "vòng hai: usage chỉ có dòng của vòng hai, artifact vòng một tải vào thư mục khác" {
  step agent_2 'Tải patch vòng một' | grep -qxF '          artifact-ids: ${{ needs.agent_1.outputs.artifact_id }}'
  step agent_2 'Tải patch vòng một' | grep -qxF '          path: round1'
  step agent_2 'Tải log vòng một' | grep -qxF '          artifact-ids: ${{ needs.verify_1.outputs.log_artifact_id }}'
  step agent_2 'Tải log vòng một' | grep -qxF '          path: feedback'
}

# Hai vòng chép nhau: mọi bước cùng tên phải giống hệt, trừ số vòng.
@test "hai vòng giống nhau ở mọi bước chung và ở cấu hình job" {
  # norm <job>: bỏ khác biệt có chủ ý.
  norm() { sed -E 's/agent_[12]/agent_N/g; s/verify_[12]/verify_N/g; s/ROUND: "[12]"/ROUND: "N"/; s/agent-output-[12]/agent-output-N/; /^ *PREVIOUS_SHA256: /d'; }
  for pair in agent verify; do
    names="$(job "${pair}_2" | sed -n 's/^      - name: //p')"
    [ "$(wc -l <<<"$names" | tr -d ' ')" -ge 7 ]
    while IFS= read -r name; do
      one="$(step "${pair}_1" "$name" | norm | sed '/^ *#/d')"
      two="$(step "${pair}_2" "$name" | norm | sed '/^ *#/d')"
      case "$pair|$name" in
        # Nguồn đầu vào khác nhau, có test riêng ở trên.
        'agent|Tải patch vòng một' | 'agent|Tải log vòng một' | 'agent|Chuẩn bị prompt' | 'agent|Checkout repo sản phẩm') continue ;;
      esac
      [ -n "$one" ] && [ "$one" = "$two" ] || { echo "$pair: $name"; diff <(echo "$one") <(echo "$two"); return 1; }
    done <<<"$names"
    # Bước ở vòng một mà vòng hai không có: chỉ hai bước gửi log.
    extra="$(comm -23 <(job "${pair}_1" | sed -n 's/^      - name: //p' | sort) <(sort <<<"$names") | paste -sd , -)"
    if [ "$pair" = agent ]; then [ "$extra" = '' ]; else [ "$extra" = 'Cắt log cho vòng hai,Gửi log cho vòng hai' ]; fi
    # environment, quyền, runner, thời gian
    head_of() { job "$1" | awk '/^    outputs:$/ {exit} !/^    (needs|if):/'; }
    [ "$(head_of "${pair}_1")" = "$(head_of "${pair}_2")" ]
  done
  # Các ID của bước xuất ra
  job agent_2 | grep -qxF '      patch_sha256: ${{ steps.patch.outputs.patch_sha256 }}'
  job agent_2 | grep -qxF '      artifact_id: ${{ steps.upload.outputs.artifact-id }}'
  job verify_2 | grep -qxF '      result: ${{ steps.verify.outputs.result }}'
  step verify_1 'Tải patch' | grep -qxF '          artifact-ids: ${{ needs.agent_1.outputs.artifact_id }}'
  step verify_2 'Tải patch' | grep -qxF '          artifact-ids: ${{ needs.agent_2.outputs.artifact_id }}'
}

# build_run <vòng đạt: 1|2>: cả run ai:build bằng script thật, từ prompt tới PR và sổ cái.
build_run() {
  local rounds="$1" want
  want="$([ "$rounds" = 1 ] && echo hai || echo ba)"
  root="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  load helper
  setup_fake_github
  cd "$BATS_TEST_TMPDIR"
  # platform thật, trừ verify.sh: chạy nó cần npm và Vitest thật.
  mkdir platform
  cp -R "$root/scripts" "$root/ai" platform/
  stub verify.sh 'mkdir -p "$OUT"; echo "AC1 đỏ: mong 200 nhận 500" >"$OUT/verify.log"
if grep -q "^+'"$want"'" "$3"; then echo pass; else echo fail_code; exit 14; fi'
  git init -q origin
  mkdir -p origin/spec origin/src origin/tests/acceptance/7
  printf -- '---\nid: 7\nstatus: approved\nsize: S\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: x\n' >origin/spec/7.md
  echo 'test stub' >origin/tests/acceptance/7/a.test.ts
  echo một >origin/src/a.ts
  git -C origin add -A
  git -C origin -c user.name=t -c user.email=t@t commit -qm one
  # Remote thật mà publish.sh đẩy nhánh lên; main của API giả trỏ vào base.
  mkdir -p srv/o
  git clone -q --bare origin srv/o/r.git
  base="$(git -C origin rev-parse HEAD)"
  # claude giả: mỗi lần gọi ghi giá trị mới, giữ lại prompt nhận được.
  mkdir bin
  cat >bin/claude <<SH
#!/usr/bin/env bash
if grep -q một src/a.ts; then echo hai >src/a.ts; cat >"$PWD/prompt-1"
else grep -q hai src/a.ts || exit 9; echo ba >src/a.ts; cat >"$PWD/prompt-2"; fi
echo '{"is_error":false,"modelUsage":{"m":{"inputTokens":1,"outputTokens":2,"cacheCreationInputTokens":3,"cacheReadInputTokens":4}}}'
SH
  chmod +x bin/claude
  export PATH="$PWD/bin:$PATH" ISSUE_NUMBER=7 MODE=build AI_ENABLED=true ANTHROPIC_BASE_URL=http://x ANTHROPIC_AUTH_TOKEN=k
  ok() { run_step "$@"; [ "$status" -eq 0 ] || { echo "$*: $output"; return 1; }; }
  for (( r = 1; r <= rounds; r++ )); do
    export ROUND=$r BASE_SHA="$base"
    # Mỗi job là một máy mới.
    mkdir "agent$r" "verify$r"
    git clone -q origin "agent$r/repo"
    git clone -q origin "verify$r/repo"
    ln -s ../platform "agent$r/platform"
    ln -s ../platform "verify$r/platform"
    cd "agent$r"
    if [ "$r" = 2 ]; then
      cp -R ../agent1/out round1
      cp -R ../verify1/feedback feedback
      PATCH_SHA256="$(shasum -a 256 round1/patch.diff | cut -d' ' -f1)"
      export PATCH_SHA256 PREVIOUS_SHA256="$PATCH_SHA256"
    fi
    ok "agent_$r" 'Chuẩn bị prompt'
    ok "agent_$r" 'Gọi model'
    ok "agent_$r" 'Tạo patch'
    sha[r]="$(got patch_sha256)"
    cp -R out "../agent-output-$r"
    cp -R out "../verify$r/out"
    cd "../verify$r"
    ok "verify_$r" 'Kiểm patch'
    ok "verify_$r" 'Chạy verify.sh'
    result[r]="$(got result)"
    [ "$r" = 2 ] || [ "${result[r]}" = pass ] || ok verify_1 'Cắt log cho vòng hai'
    cd ..
  done
  # publish: ID artifact giả là số vòng, nên tải nhầm vòng thì patch cũng nhầm.
  mkdir publish
  git clone -q --depth 1 "file://$PWD/origin" publish/repo
  ln -s ../platform publish/platform
  echo "$base" >"$FAKE_GH_STATE/refs/heads_main"
  export PR_AUTHOR=bot GITHUB_SERVER_URL="file://$PWD/srv" GITHUB_RUN_ID=111 GITHUB_RUN_ATTEMPT=1
  cd publish
  RESULT_1="${result[1]}" RESULT_2="${result[2]:-}" ARTIFACT_1=1 ARTIFACT_2=2 \
    SHA_1="${sha[1]}" SHA_2="${sha[2]:-}" ok publish 'Chọn vòng đạt'
  PATCH_SHA256="$(got patch_sha256)" ROUND="$(got round)"
  export PATCH_SHA256 ROUND
  cp -R "../agent-output-$(got artifact_id)" out
  ok publish 'Tạo PR'
  [[ "$output" == *"PR #501"* ]] || return 1
  cd ..

  # PR: đúng một nhánh trên base, đúng patch của vòng đạt, SPEC chỉ đổi status.
  pr="$FAKE_GH_STATE/pulls/501.json"
  [ "$(ls "$FAKE_GH_STATE/pulls")" = 501.json ]
  branch="$(jq -r .head.ref "$pr")"
  [ "$branch" = ai/build-7-111-1 ]
  remote() { git -C srv/o/r.git "$@"; }
  [ "$(remote rev-parse "$branch^")" = "$base" ]
  [ "$(remote diff --name-only "$base" "$branch" | paste -sd , -)" = spec/7.md,src/a.ts ]
  [ "$(remote show "$branch:src/a.ts")" = "$want" ]
  [ "$(remote diff -U0 "$base" "$branch" -- spec/7.md | grep '^[-+][^-+]' | paste -sd , -)" = '-status: approved,+status: done' ]
  body="$(jq -r .body "$pr")"
  [[ "$body" == *"Số vòng: $rounds"$'\n'* ]] || return 1
  [[ "$body" == *'| AC1 | `x` |'* ]] || return 1
  [[ "$body" == *"<!-- ai-patch:${sha[rounds]} base:$base -->" ]] || return 1

  # finalize: nhãn và sổ cái.
  seed_lock 111 7 1796083000 3000
  export NOW=1796083200 RUN_ID=111 RUN_ATTEMPT=1 RUN_URL=u
  needs="$(jq -nc --arg one "${result[1]}" --arg two "${result[2]:-}" '
    {result: "success"} as $ok | {result: "skipped"} as $skip
    | {gate: $ok, agent_1: $ok, verify_1: ($ok + {outputs: {result: $one}}), publish: $ok}
    + if $two == "" then {agent_2: $skip, verify_2: $skip}
      else {agent_2: $ok, verify_2: ($ok + {outputs: {result: $two}})} end')"
  NEEDS="$needs" ok finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái'
  has_label 7 ai:done
  [ "$(jq -c '[.result,.rounds,.tokens,(.usage|length)]' "$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl")" = \
    "[\"success\",$rounds,$((rounds * 10)),$rounds]" ]
}

@test "nối bằng script thật: build đạt vòng một, từ prompt tới PR và sổ cái" {
  build_run 1
  [ ! -e prompt-2 ]
}

@test "nối bằng script thật: build đạt vòng hai, PR mang patch vòng hai" {
  build_run 2
  [ "${result[1]},${result[2]}" = fail_code,pass ]
  [ "$(grep -c 'mong 200 nhận 500' prompt-1)" = 0 ]
  grep -q 'mong 200 nhận 500' prompt-2
  grep -q '^+hai' prompt-2
  [ "${sha[1]}" != "${sha[2]}" ]
}

@test "build: publish không tạo được PR thì không có ai:done" {
  load helper
  setup_fake_github
  cd "$BATS_TEST_TMPDIR"
  ln -s "$(cd "$BATS_TEST_DIRNAME/../.." && pwd)" platform
  export MODE=build ISSUE_NUMBER=7 NOW=1796083200 RUN_ID=111 RUN_ATTEMPT=1 RUN_URL=u
  for r in failure skipped; do
    seed_lock 111 7 1796083000 3000
    NEEDS='{"gate":{"result":"success"},"agent_1":{"result":"success"},"verify_1":{"result":"success","outputs":{"result":"pass"}},"agent_2":{"result":"skipped"},"verify_2":{"result":"skipped"},"publish":{"result":"'$r'","outputs":{"reason":"base_moved"}}}' \
      run_step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái'
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    has_label 7 ai:failed
    lacks_label 7 ai:done
  done
}

@test "model_called: true được ghi trước khi gọi model; false khi chắc chắn không gọi" {
  cd "$BATS_TEST_TMPDIR"
  for j in agent_1 agent_2; do
    job "$j" | grep -qxF "      model_called: \${{ steps.agent.outputs.called || (steps.agent.outcome == 'skipped' && 'false') || '' }}"
    stub run_model.sh 'cp "$GITHUB_OUTPUT" seen; exit 12'
    AI_ENABLED=true run_step "$j" 'Gọi model'
    grep -qx 'called=true' seen
    [ "$(got called)" = true ]
    AI_ENABLED=false run_step "$j" 'Gọi model'
    [ "$(got called)" = false ]
  done
}

# --- Địa chỉ OmniRoute không ra log công khai (TASK-009) ---

@test "địa chỉ OmniRoute là secret của job agent, không qua input hay biến repo" {
  caller="$BATS_TEST_DIRNAME/../../bootstrap/product/.github/workflows/agent.yml"
  [ "$(cat "$WF" "$caller" | grep -ciE '(inputs|vars)\.omniroute|omniroute_(health|base)_url:.*vars')" = 0 ]
  for s in OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL; do
    grep -qxF "      $s: \${{ secrets.$s }}" "$caller" || return 1
    for j in agent_1 agent_2; do job "$j" | grep -qF "secrets.$s" || return 1; done
    for j in gate verify_1 verify_2 publish finalize; do
      [ "$(job "$j" | grep -cF "$s")" = 0 ] || return 1
    done
  done
}

@test "che địa chỉ: chạy trước mọi bước mạng, tách đúng tên máy" {
  cd "$BATS_TEST_TMPDIR"
  for j in agent_1 agent_2; do
    [ "$(job "$j" | sed -nE 's/^      - name: //p' | sed -n 2p)" = 'Che địa chỉ OmniRoute' ] || return 1
    while read -r url host; do
      HEALTH_URL="$url" BASE_URL=https://khac.invalid/v1 run_step "$j" 'Che địa chỉ OmniRoute'
      [ "$status" -eq 0 ] || { echo "$url: $output"; return 1; }
      [ "$output" = "::add-mask::$host"$'\n''::add-mask::khac.invalid' ] || { echo "$url: $output"; return 1; }
    done <<'LIST'
http://may.tailnet.invalid:8080/health may.tailnet.invalid
https://may.invalid may.invalid
http://omni:20128/x omni
http://u:p@may.invalid:1/x?y=z@w may.invalid
http://may.invalid?x=1 may.invalid
http://100.64.0.1:9/health 100.64.0.1
http://[fd7a:115c::1]:9/health fd7a:115c::1
LIST
  done
}

@test "che địa chỉ: trống hoặc không tách được thì dừng với infra, không in giá trị" {
  cd "$BATS_TEST_TMPDIR"
  for j in agent_1 agent_2; do
    for bad in '' may-bi-mat.invalid 'http://' 'http:///x' 'http://may-bi-mat .invalid/' 'http://may-bi-mat.invalid/x y' $'http://may-bi-mat.invalid/x\n' $'http://may-bi-mat.invalid\n::notice::x'; do
      HEALTH_URL="$bad" BASE_URL=http://khac.invalid run_step "$j" 'Che địa chỉ OmniRoute'
      [ "$status" -ne 0 ] || { echo "nhận: $bad"; return 1; }
      [[ "$output" != *may-bi-mat* ]] || return 1
      HEALTH_URL=http://khac.invalid BASE_URL="$bad" run_step "$j" 'Che địa chỉ OmniRoute'
      [ "$status" -ne 0 ] || return 1
      [[ "$output" != *may-bi-mat* ]] || return 1
    done
    job "$j" | grep -qF "steps.mask.outcome == 'failure'" || return 1
  done
}

@test "Preflight: curl lỗi thì chỉ in mã, không có tên máy" {
  cd "$BATS_TEST_TMPDIR"
  for j in agent_1 agent_2; do
    HEALTH_URL=http://may-bi-mat.invalid:9/health run_step "$j" 'Preflight OmniRoute'
    [ "$status" -eq 1 ] || return 1
    [[ "$output" != *may-bi-mat* ]] || { echo "$output"; return 1; }
    [[ "$output" == *"mã curl 6, HTTP 000"* ]] || { echo "$output"; return 1; }
  done
}

@test "Tailscale: chế độ quiet ở cả hai job agent, để debug logging không in tên máy và IP" {
  [ "$(grep -c 'uses: tailscale/github-action@' "$WF")" = 2 ]
  for j in agent_1 agent_2; do
    job "$j" | awk '/uses: tailscale\/github-action@/ {on = 1; next} /^      - / {on = 0} on' \
      | grep -qxF '          log-mode: quiet' || { echo "$j"; return 1; }
  done
}
