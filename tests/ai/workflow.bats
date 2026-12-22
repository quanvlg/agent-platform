#!/usr/bin/env bats
# .github/workflows/agent.yml: điều kiện job và bước chặn chạy lại lẻ job.

setup() { WF="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"; }

job() { awk -v j="  $1:" '$0==j {on=1; next} /^  [a-z_0-9]+:$/ {on=0} on' "$WF"; }
first_step() { job "$1" | awk '/^    steps:$/ {s=1; next} s && /^      - / {print; exit}'; }
# Thân `run: |` của bước đầu tiên.
first_run() {
  job "$1" | awk '/^    steps:$/ {s=1; next} s && /^      - / {n++} n==2 {exit}
    n==1 && /^        run: \|$/ {r=1; next} r && /^          / {print substr($0, 11); next} {r=0}'
}

@test "agent, verify, publish: bước đầu chặn khi attempt khác attempt của gate" {
  for j in agent verify publish; do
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
  for j in agent verify publish; do
    ! job "$j" | grep -qE 'continue-on-error' || return 1
  done
  job gate | grep -qF 'attempt: ${{ steps.gate.outputs.attempt }}'
  job gate | grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}'
  job verify | grep -qF 'needs: [gate, agent]'
  job publish | grep -qF 'needs: [gate, agent, verify]'
}

@test "điều kiện job: agent theo proceed; finalize always() khi đã khoá" {
  job agent | grep -qxF "    if: needs.gate.outputs.proceed == 'true'"
  job finalize | grep -qxF "    if: always() && needs.gate.outputs.locked == 'true'"
  job finalize | grep -qxF "    needs: [gate, agent, verify, publish]"
}

# step <job> <tên>: nội dung một bước; body: thân `run: |` của nội dung đó.
step() { job "$1" | awk -v n="      - name: $2" '/^      - / {on=($0==n)} on'; }
body() { awk '/^        run: \|$/ {r=1; next} r && /^          / {print substr($0, 11); next} {r=0}'; }

@test "finalize: tải usage theo ID của attempt này, lỗi hay treo cũng không chặn nhả khoá" {
  s="$(step finalize 'Tải usage của agent')"
  grep -qxF "        if: needs.agent.outputs.artifact_id != '' && needs.gate.outputs.attempt == github.run_attempt" <<<"$s"
  grep -qxF "        continue-on-error: true" <<<"$s"
  grep -qE '^        timeout-minutes: [12]$' <<<"$s"
  grep -qF 'artifact-ids: ${{ needs.agent.outputs.artifact_id }}' <<<"$s"
  grep -qxF '          path: agent-output' <<<"$s"
  s="$(step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái')"
  grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}' <<<"$s"
  grep -qxF '          USAGE_FILE: agent-output/usage.jsonl' <<<"$s"
}

@test "agent: xuất ID artifact; agent lỗi vẫn upload usage" {
  job agent | grep -qxF '      artifact_id: ${{ steps.upload.outputs.artifact-id }}'
  job agent | grep -qxF "        if: always() && (steps.agent.outcome != 'skipped' || steps.fake.outcome != 'skipped')"
}

@test "agent giả: usage.jsonl mẫu được finalize nhận" {
  cd "$BATS_TEST_TMPDIR"
  bash -c "$(step agent 'Agent giả (ai:build)' | body)"
  [ -s out/usage.jsonl ]
  load helper
  setup_fake_github
  seed_lock 111 7 1 3000
  RUN_ID=111 RUN_ATTEMPT=1 ISSUE_NUMBER=7 MODE=plan RESULT=success RUN_URL=u NOW=1796083200 \
    USAGE_FILE=out/usage.jsonl run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ "$(jq '.tokens > 0' "$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl")" = true ]
}

@test "finalize: tính RESULT, REASON và AGENT_REASON từ needs" {
  cd "$BATS_TEST_TMPDIR"
  mkdir -p platform/scripts/ai
  printf '#!/usr/bin/env bash\necho "$RESULT|$REASON|$AGENT_REASON"\n' > platform/scripts/ai/finalize.sh
  chmod +x platform/scripts/ai/finalize.sh
  script="$(step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái' | body)"
  # needs <agent> <verify> <outputs của agent> [publish] [outputs của verify] [outputs của publish]
  needs() {
    jq -nc --arg a "$1" --arg v "$2" --argjson o "$3" --arg p "${4:-success}" --argjson vo "${5:-null}" --argjson po "${6:-null}" \
      '{gate:{result:"success"},agent:{result:$a,outputs:$o},verify:{result:$v,outputs:$vo},publish:{result:$p,outputs:$po}}'
  }
  # Lý do của verify và publish cũng tới finalize
  NEEDS="$(needs success failure '{"reason":""}' skipped '{"reason":"patch_forbidden"}')" run bash -c "$script"
  [ "$output" = 'failure|verify: failure,publish: skipped|patch_forbidden' ]
  NEEDS="$(needs success success '{"reason":""}' failure '{"reason":""}' '{"reason":"base_moved"}')" run bash -c "$script"
  [ "$output" = 'failure|publish: failure|base_moved' ]
  NEEDS="$(needs failure skipped '{"reason":"quota"}')" run bash -c "$script"
  [ "$output" = 'failure|agent: failure,verify: skipped|quota' ]
  NEEDS="$(needs failure skipped '{}')" run bash -c "$script"
  [ "$output" = 'failure|agent: failure,verify: skipped|' ]
  # agent đạt mà verify lỗi: reason của agent không giải thích được lỗi này
  NEEDS="$(needs success failure '{"reason":"quota"}')" run bash -c "$script"
  [ "$output" = 'failure|verify: failure|' ]
  NEEDS="$(needs skipped skipped '{}')" run bash -c "$script"
  [ "$output" = 'failure|agent: skipped,verify: skipped|' ]
  NEEDS="$(needs success success '{}')" run bash -c "$script"
  [ "$output" = 'success||' ]
}

# --- Nối plan (W009-5) ---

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
  run bash -e -c "$script"
}
# got <khoá>: giá trị cuối cùng trong GITHUB_OUTPUT, như Actions.
got() { sed -n "s/^$1=//p" "$GITHUB_OUTPUT" | tail -n 1; }

@test "plan: mỗi bước thật chỉ chạy ở plan, bước giả chỉ ở build" {
  while IFS='|' read -r j name; do
    step "$j" "$name" | grep -qxF "        if: needs.gate.outputs.mode == 'plan'" || { echo "$j: $name"; return 1; }
  done <<'LIST'
agent|Checkout platform
agent|Checkout repo sản phẩm
agent|Cài Claude Code
agent|Chuẩn bị prompt
agent|Gọi model
agent|Tạo patch
verify|Checkout platform
verify|Checkout repo sản phẩm
verify|Kiểm patch
verify|Cài thư viện
verify|Chạy verify.sh
publish|Tải patch
publish|Checkout platform
publish|Checkout repo sản phẩm
publish|Lấy token App
publish|Tạo PR
LIST
  for s in 'agent|Agent giả (ai:build)' 'verify|Verify giả (ai:build)' 'publish|Publish giả (ai:build)'; do
    step "${s%%|*}" "${s#*|}" | grep -qxF "        if: needs.gate.outputs.mode == 'build'" || { echo "$s"; return 1; }
  done
}

@test "key model chỉ có ở bước Gọi model; các job khác không thấy" {
  [ "$(grep -cF 'secrets.OMNIROUTE_CI_KEY' "$WF")" -eq 1 ]
  step agent 'Gọi model' | grep -qxF '          ANTHROPIC_AUTH_TOKEN: ${{ secrets.OMNIROUTE_CI_KEY }}'
  step agent 'Gọi model' | grep -qxF '          AI_ENABLED: ${{ vars.AI_ENABLED }}'
}

@test "verify: không environment, không secret, chỉ contents: read" {
  [ -n "$(step verify 'Chạy verify.sh')" ]
  ! job verify | grep -qE 'secrets\.|environment:|GH_TOKEN|github\.token|: write' || return 1
  [ "$(job verify | awk '/^    permissions:/ {p=1; next} p && /^      / {print; next} {p=0}')" = '      contents: read' ]
}

@test "publish: token chỉ ghi contents và pull-requests, không chạy code sản phẩm" {
  [ "$(step publish 'Lấy token App' | grep -oE 'permission-[a-z-]+: [a-z]+' | sort | paste -sd , -)" = \
    'permission-contents: write,permission-pull-requests: write' ]
  ! job publish | grep -qE 'actions/setup|npm |uv |working-directory' || return 1
  step publish 'Tạo PR' | grep -qxF '          AI_ENABLED: ${{ vars.AI_ENABLED }}'
  step publish 'Tạo PR' | grep -qxF '          PATCH_SHA256: ${{ needs.agent.outputs.patch_sha256 }}'
  step publish 'Tạo PR' | grep -qxF '          BASE_SHA: ${{ needs.agent.outputs.base_sha }}'
  step publish 'Tạo PR' | grep -qxF '          PR_AUTHOR: ${{ steps.app.outputs.app-slug }}[bot]'
}

@test "mọi checkout không giữ credential; verify và publish checkout đúng base_sha" {
  [ "$(grep -c 'uses: actions/checkout@' "$WF")" -eq "$(grep -c 'persist-credentials: false' "$WF")" ]
  for j in verify publish; do
    step "$j" 'Checkout repo sản phẩm' | grep -qxF '          ref: ${{ needs.agent.outputs.base_sha }}'
  done
}

@test "không nội suy biểu thức vào thân run" {
  ! awk '/^ *(- )?run: / {r=1; ind=match($0, /[^ ]/); if ($0 ~ /\$\{\{/) print; next}
    r && NF && match($0, /[^ ]/) <= ind {r=0} r && /\$\{\{/ {print}' "$WF" | grep . || return 1
}

@test "check_patch chạy trước khi cài thư viện và verify.sh" {
  order="$(job verify | grep -nE 'name: (Kiểm patch|Cài thư viện|Chạy verify.sh)$' | sed 's/.*name: //' | paste -sd , -)"
  [ "$order" = 'Kiểm patch,Cài thư viện,Chạy verify.sh' ]
}

@test "Claude Code ghim một phiên bản, cài trước khi có key" {
  step agent 'Cài Claude Code' | grep -qE '^          CLAUDE_VERSION: [0-9]+\.[0-9]+\.[0-9]+$'
  ! step agent 'Cài Claude Code' | grep -q secrets || return 1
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
  CLAUDE_SHA512="$(printf '0%.0s' {1..128})" run_step agent 'Cài Claude Code'
  [ "$status" -ne 0 ]
  [ ! -e ran ]
  [ ! -e gh_path ]
  CLAUDE_SHA512="$(shasum -a 512 fake.tgz | cut -d' ' -f1)" run_step agent 'Cài Claude Code'
  [ "$status" -eq 0 ]
  [ -e ran ]
  [ "$(cat gh_path)" = "$RUNNER_TEMP/claude" ]
}

@test "gọi model: AI_ENABLED khác true thì không gọi, lý do ai_disabled" {
  cd "$BATS_TEST_TMPDIR"
  stub run_model.sh 'echo "$*" >called'
  for v in false '' TRUE; do
    AI_ENABLED="$v" run_step agent 'Gọi model'
    [ "$status" -eq 9 ]
    [ "$(got reason)" = ai_disabled ]
    [ ! -e called ]
  done
  AI_ENABLED=true run_step agent 'Gọi model'
  [ "$status" -eq 0 ]
  [ "$(got reason)" = '' ]
  [ "$(cat called)" = "boss 1 $RUNNER_TEMP/prompt/prompt.md repo out" ]
}

@test "gọi model: mã 10, 11, 12 thành quota, timeout, model_error; 1 là infra; 2 không có lý do" {
  cd "$BATS_TEST_TMPDIR"
  export AI_ENABLED=true
  for c in 10:quota 11:timeout 12:model_error 1:infra 2:; do
    stub run_model.sh "exit ${c%%:*}"
    run_step agent 'Gọi model'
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
  run_step agent 'Chuẩn bị prompt'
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
  BASE_SHA="$BASE" ISSUE_NUMBER=7 run_step agent 'Tạo patch'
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
  run_step agent 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  mkdir -p out
  printf '#!/bin/sh\ntouch "%s/pwned"\n' "$PWD" >hook
  chmod +x hook
  # Model dựng .git trong thư mục submodule, cấu hình chạy lệnh
  cp -R sub/.git repo/lib/.git
  git -C repo/lib config core.fsmonitor "$PWD/hook"
  echo 2 >repo/lib/f
  export BASE_SHA="$BASE" ISSUE_NUMBER=7
  run_step agent 'Tạo patch'
  [ "$status" -eq 1 ]
  [ "$(got reason)" = patch_forbidden ]
  [ "$(got patch_sha256)" = '' ]
  [ ! -e pwned ]
  # .git ở gốc, và .git là file
  mv repo/lib/.git moved
  echo 'gitdir: ../moved' >repo/.git
  run_step agent 'Tạo patch'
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
  run_step agent 'Tạo patch'
  [ "$status" -eq 0 ]
  ! grep -q 'GIT binary patch' out/patch.diff || return 1
  grep -qxF '+chữ' out/patch.diff
  printf 'a\0b' >repo/b.test.ts
  run_step agent 'Tạo patch'
  [ "$status" -eq 0 ]
  [ "$(grep -c 'GIT binary patch' out/patch.diff)" -eq 1 ]
}

@test "verify: tổng giờ của bước cài và bước kiểm nhỏ hơn giờ của job; quá giờ là infra" {
  t() { step verify "$1" | sed -nE 's/^        timeout-minutes: ([0-9]+)$/\1/p'; }
  [ -n "$(t 'Cài thư viện')" ]
  # verify.sh plan: cài Python 180s, test chấp nhận 180s, mỗi lệnh thêm tới 10s để dừng tiến trình.
  [ "$(t 'Chạy verify.sh')" -ge 7 ]
  all="$(job verify | sed -nE 's/^    timeout-minutes: ([0-9]+)$/\1/p')"
  (( $(t 'Cài thư viện') + $(t 'Chạy verify.sh') < all )) || return 1
  # Bước quá giờ không kịp ghi output, chỉ còn outcome.
  expr="$(job verify | awk '/^      reason: / {on=1; next} on && /^        / {print; next} {on=0}')"
  for id in setup verify; do
    grep -qF "steps.$id.outcome == 'failure'" <<<"$expr"
  done
}

@test "tạo patch: model không đổi gì là model_error" {
  cd "$BATS_TEST_TMPDIR"
  prepared_repo
  mkdir -p out
  BASE_SHA="$BASE" ISSUE_NUMBER=7 run_step agent 'Tạo patch'
  [ "$status" -eq 1 ]
  [ "$(got reason)" = model_error ]
}

@test "kiểm patch: mã 7 thành patch_forbidden, giữ mã thoát" {
  cd "$BATS_TEST_TMPDIR"
  for c in 0: 7:patch_forbidden 1: 2:; do
    stub check_patch.sh "echo \"\$*\" >called; exit ${c%%:*}"
    ISSUE_NUMBER=7 run_step verify 'Kiểm patch'
    [ "$status" -eq "${c%%:*}" ]
    [ "$(got reason)" = "${c#*:}" ]
  done
  [ "$(cat called)" = 'plan 7 S out/patch.diff repo' ]
}

@test "verify: chỉ nhận dòng cuối trong danh sách cho phép, khi script thoát 0" {
  cd "$BATS_TEST_TMPDIR"
  export ISSUE_NUMBER=7
  # <thân script>|<mã thoát của bước>|<result>|<reason>
  while IFS='|' read -r code rc result reason; do
    stub verify.sh "$code"
    run_step verify 'Chạy verify.sh'
    [ "$status" -eq "$rc" ] || { echo "$code"; return 1; }
    [ "$(got result)" = "$result" ]
    [ "$(got reason)" = "$reason" ]
  done <<'LIST'
echo pass|0|pass|
echo fail_code; echo pass|0|pass|
echo pass; echo fail_code|1|fail_code|spec_invalid
echo fail_infra|1|fail_infra|infra
echo pass; exit 1|1|fail_infra|infra
echo pass; echo passed|1|fail_infra|infra
true|1|fail_infra|infra
echo "reason=x" >>"$GITHUB_OUTPUT"; echo "result=pass" >>"$GITHUB_OUTPUT"; echo fail_code|1|fail_code|spec_invalid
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
}

@test "agent, verify, publish: job xuất reason, lỗi mạng hay cài đặt là infra" {
  # Mọi bước có id trong biểu thức phải tồn tại trong cùng job, nếu không lý do mất lặng lẽ.
  for j in agent verify publish; do
    expr="$(job "$j" | awk '/^      reason: / {on=1; print; next} on && /^        / {print; next} {on=0}')"
    [[ "$expr" == *"'infra'"* ]] || return 1
    ids="$(grep -oE 'steps\.[a-z_]+' <<<"$expr" | sort -u | sed 's/steps\.//')"
    [ -n "$ids" ]
    for id in $ids; do
      job "$j" | grep -qE "^      (- |  )id: $id\$" || { echo "$j thiếu id $id"; return 1; }
    done
  done
  job agent | grep -qxF '      base_sha: ${{ steps.prepare.outputs.base_sha }}'
  job agent | grep -qxF '      patch_sha256: ${{ steps.patch.outputs.patch_sha256 }}'
  job verify | grep -qxF '      result: ${{ steps.verify.outputs.result }}'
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
  EXPECTED_SHA256="$(printf '%s' "$ISSUE_BODY" | shasum -a 256 | cut -d' ' -f1)" run_step agent 'Chuẩn bị prompt'
  [ "$status" -eq 0 ]
  base="$(got base_sha)"
  AI_ENABLED=true ANTHROPIC_BASE_URL=http://x ANTHROPIC_AUTH_TOKEN=k run_step agent 'Gọi model'
  [ "$status" -eq 0 ]
  [ -s out/usage.jsonl ]
  BASE_SHA="$base" run_step agent 'Tạo patch'
  [ "$status" -eq 0 ]
  # Job verify là máy khác, checkout sạch tại base_sha.
  mv repo repo-agent
  mv clean repo
  run_step verify 'Kiểm patch'
  [ "$status" -eq 0 ]
}

@test "verify không dùng cache: code của AI không ghi được vào cache mà CI dùng lại" {
  step verify 'Cài thư viện' | grep -qxF '          cache: "false"'
  ! job verify | grep -q 'actions/cache' || return 1
  # Action setup: một input tắt mọi đường cache. setup-node còn tự bật theo packageManager.
  a="$BATS_TEST_DIRNAME/../../.github/actions/setup/action.yml"
  [ "$(awk '/^  cache:$/ {on=1; next} on && /^  [a-z]/ {exit} on && /default:/ {print $2}' "$a")" = '"true"' ]
  grep -qxF "        cache: \${{ inputs.cache == 'true' && 'npm' || '' }}" "$a"
  grep -qxF '        package-manager-cache: ${{ inputs.cache }}' "$a"
  grep -qxF '        enable-cache: ${{ inputs.cache }}' "$a"
}

@test "ci và product-ci giữ cache mặc định của action setup" {
  for f in ci product-ci; do
    ! grep -qE '^ +cache:' "$BATS_TEST_DIRNAME/../../.github/workflows/$f.yml" || return 1
  done
}
