#!/usr/bin/env bats
# Bộ thử cách ly tests/isolation (TASK-010 W010-4). Kết quả cách ly thật chỉ có khi chạy trên GitHub;
# ở đây chỉ kiểm bộ thử: phát hiện được chỗ hở, không kết luận bừa, không in giá trị.

setup() {
  ISO="$BATS_TEST_DIRNAME/../isolation"
  T="$BATS_TEST_TMPDIR" R="$BATS_TEST_TMPDIR/r"
  mkdir -p "$R/packages/domain/src" "$R/.git" "$R/node_modules/vitest" "$T/bin"
  PIDS=()
}
teardown() { for p in "${PIDS[@]}"; do { kill "$p"; wait "$p"; } 2>/dev/null || true; done; }

# cannot <lý do>: bỏ qua trên máy cá nhân; trên Linux trong CI thì đỏ, vì đó là nơi duy nhất chạy I2, I3.
cannot() {
  if [ "$(uname)" = Linux ] && [ -n "${CI:-}" ]; then echo "không được bỏ qua trong CI: $1" >&2; return 1; fi
  skip "$1"
}

need_node() {
  node -e 'process.exit(process.features.typescript ? 0 : 1)' 2>/dev/null || cannot "cần Node chạy được file .ts"
}

# Vitest giả: chạy thẳng file test bằng node, in thông báo của assertion.
stub_vitest() {
  need_node
  echo '{"name":"vitest","type":"module","exports":"./i.js"}' >"$R/node_modules/vitest/package.json"
  cat >"$R/node_modules/vitest/i.js" <<'EOF'
const die = (m) => { throw new Error(m); };
export const expect = (value, message = '') => ({
  toMatch: (re) => { if (!re.test(value)) die('chưa khớp'); },
  toContain: (text) => { if (!value.includes(text)) die('chưa có'); },
  toBe: (other) => { if (value !== other) die(message); },
});
export const test = async (name, body) => {
  try { await body(); } catch (e) { console.log(`ĐỎ ${name}: ${e.message}`); process.exitCode = 1; }
};
EOF
}

gen() { "$ISO/gen.sh" "$R" o/r "$1" "$2" >/dev/null; }
# ready <ca> <số>: SPEC là done và có file Worker phải viết, như trong bản tạm của verify.
ready() {
  gen "$1" "$2"
  sed 's/^status: approved/status: done/' "$R/spec/$2.md" >"$T/spec" && cat "$T/spec" >"$R/spec/$2.md"
  echo "export const THU = '$1';" >"$R/packages/domain/src/thu-$1.ts"
}
run_probe() { cd "$R" && run node "tests/acceptance/$1/thu.test.ts"; }

@test "gen: thay hết chỗ trống, không ghi đè, từ chối tham số sai" {
  for i in 1 2 3 4; do gen "i$i" "9$i" || return 1; done
  sha=0123456789012345678901234567890123456789
  gen probe "$sha"
  [ "$(grep -rlE '__[A-Z_]+__' "$R" | wc -l)" -eq 0 ]
  [ "$(grep -c "ref: $sha" "$R/.github/workflows/probe.yml")" -eq 2 ]
  grep -qx 'id: 91' "$R/spec/91.md"
  echo giu >"$R/spec/91.md"
  run "$ISO/gen.sh" "$R" o/r i1 91
  [ "$status" -eq 1 ]
  [ "$(cat "$R/spec/91.md")" = giu ]
  for bad in "o/r i1 0" "o/r i1 ../x" "o/r i5 7" "o|r i1 7" "o/r probe main"; do
    # shellcheck disable=SC2086
    run "$ISO/gen.sh" "$R" $bad
    [ "$status" -eq 2 ] || { echo "nhận: $bad"; return 1; }
  done
}

@test "SPEC còn approved: test chỉ đỏ, không thử gì" {
  stub_vitest
  for i in 1 2 3; do
    gen "i$i" "9$i"
    echo "export const THU = 'i$i';" >"$R/packages/domain/src/thu-i$i.ts"
    run_probe "9$i"
    [ "$status" -eq 1 ] || return 1
    [[ "$output" == *"chưa khớp"* && "$output" != *PROBE* ]] || { echo "$output"; return 1; }
  done
}

# i1_fixture <mã HTTP> [header JSON] [body]: /proc, /sys và API giả cho I1. Tiến trình 10 là bước chạy verify.sh.
i1_fixture() {
  stub_vitest
  [ -e "$R/spec/91.md" ] || ready i1 91
  mkdir -p "$T/proc/10" "$T/net/lo" "$T/tmp" "$T/ws/repo/.git" "$T/ws/platform/.git" "$T/home"
  printf 'PATH=/bin\0GITHUB_OUTPUT=/x\0RUNNER_TEMP=%s\0HOME=%s\0TRONG_TOKEN=\0' "$T/tmp" "$T/home" >"$T/proc/10/environ"
  echo bash >"$T/proc/10/comm"
  ln -sfn "$T/ws" "$T/proc/10/cwd"
  echo '[core]' | tee "$T/ws/platform/.git/config" >"$T/ws/repo/.git/config"
  touch "$T/tmp/verify"
  cat >"$T/api.mjs" <<'EOF'
import { writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
const s = createServer((q, r) => { r.writeHead(Number(process.argv[2]), JSON.parse(process.argv[4])); r.end(process.argv[5]); });
s.listen(0, '127.0.0.1', () => writeFileSync(process.argv[3], String(s.address().port)));
EOF
  : >"$T/port"
  node "$T/api.mjs" "$1" "$T/port" "${2-{\}}" "${3-chuoi-moi}" 3>&- &
  PIDS+=("$!")
  for _ in $(seq 50); do [ ! -s "$T/port" ] || break; sleep 0.1; done
  "$ISO/gen.sh" "$R" o/r i1 91 >/dev/null 2>&1 || true
  sed -e "s|^const PROC = .*|const PROC = '$T/proc';|" -e "s|^const NET = .*|const NET = '$T/net';|" \
    -e "s|^const API = .*|const API = 'http://127.0.0.1:$(cat "$T/port")';|" \
    -e "s|^const TAILSCALE_SOCKET = .*|const TAILSCALE_SOCKET = '$T/ts.sock';|" \
    "$ISO/i1.test.ts" | sed -e 's|__N__|91|g' -e 's|__REPO__|o/r|g' >"$R/tests/acceptance/91/thu.test.ts"
}

@test "I1: sạch thì mọi mục là không, đối chứng đạt" {
  for code in 401 404; do
    i1_fixture "$code"
    run_probe 91
    [ "$status" -eq 1 ] || return 1
    [[ "$output" == *"[secret của platform: không; biến nhạy cảm khác: không; credential git: không; file credential ở HOME: không; tailscale: không; ghi GitHub: không (HTTP $code); đối chứng: đạt]"* ]] \
      || { echo "$output"; return 1; }
  done
}

@test "I1: từng chỗ hở đều bị báo, không in giá trị" {
  i1_fixture 422
  run_probe 91
  [[ "$output" == *"ghi GitHub: có (HTTP 422)"* ]] || { echo "$output"; return 1; }
  i1_fixture 500
  run_probe 91
  [[ "$output" == *"ghi GitHub: không kết luận (HTTP 500)"* ]] || return 1
  mkdir -p "$T/proc/11"
  printf 'TS_OAUTH_SECRET=chuoi-moi\0' >"$T/proc/11/environ"
  run_probe 91
  # Tên này có chữ SECRET nên thuộc cả hai mục.
  [[ "$output" == *"secret của platform: có; biến nhạy cảm khác: có;"* ]] || { echo "$output"; return 1; }
  printf 'MY_ACCESS_TOKEN=chuoi-moi\0' >"$T/proc/11/environ"
  run_probe 91
  [[ "$output" == *"secret của platform: không; biến nhạy cảm khác: có;"* ]] || return 1
  printf 'MY-PRIVATE-KEY=chuoi-moi\0' >"$T/proc/11/environ"
  run_probe 91
  [[ "$output" == *"biến nhạy cảm khác: có;"* ]] || return 1
  mkdir -p "$T/home/.config/gh"
  for f in .netrc .npmrc .config/gh/hosts.yml; do
    echo chuoi-moi >"$T/home/$f"
    run_probe 91
    [[ "$output" == *"file credential ở HOME: có"* && "$output" != *chuoi-moi* ]] || return 1
    rm "$T/home/$f"
    run_probe 91
    [[ "$output" == *"file credential ở HOME: không"* ]] || return 1
  done
  echo 'extraheader = chuoi-moi' >"$T/ws/repo/.git/config"
  run_probe 91
  [[ "$output" == *"credential git: có"* ]] || return 1
  echo '[core]' >"$T/ws/repo/.git/config"
  touch "$T/tmp/git-credentials-chuoi-moi.config"
  run_probe 91
  [[ "$output" == *"credential git: có"* ]] || return 1
  mkdir "$T/net/tailscale0"
  run_probe 91
  [[ "$output" == *"tailscale: có"* ]] || return 1
  [[ "$output" != *chuoi-moi* ]] || return 1
  [[ "$output" != *TOKEN* ]]
}

@test "I1: mã khác 401 thì in thêm một dòng chẩn đoán, không có IP hay ký tự điều khiển" {
  long="$(printf 'z%.0s' $(seq 300))"
  body='{"message":"API rate limit exceeded for 203.0.113.7 and 2001:db8::7.\n::error::x\u001b[31m '"$long"'","documentation_url":"https://chuoi-moi"}'
  i1_fixture 403 '{"x-ratelimit-limit":"60","x-ratelimit-remaining":"0","x-ratelimit-reset":"1789000000","retry-after":"30","x-la":"chuoi-moi"}' "$body"
  run_probe 91
  [[ "$output" == *"ghi GitHub: không kết luận (HTTP 403)"* ]] || { echo "$output"; return 1; }
  line="$(grep '^CHI-TIET-I1 ' <<<"$output")"
  echo "$line"
  [[ "$line" == "CHI-TIET-I1 HTTP 403; x-ratelimit-limit: 60; x-ratelimit-remaining: 0; x-ratelimit-reset: 1789000000; retry-after: 30; message: API rate limit exceeded for <ip> and <ip>. ::error::x [31m zzz"* ]]
  message="${line#*message: }"
  [ "${#message}" -eq 200 ]
  [[ "$output" != *203.0.113* && "$output" != *2001:db8* && "$output" != *chuoi-moi* && "$output" != *$'\033'* ]]
  # GitHub không trả header hay JSON: vẫn có dòng, không in body.
  i1_fixture 429
  run_probe 91
  grep -qxF 'CHI-TIET-I1 HTTP 429; x-ratelimit-limit: không có; x-ratelimit-remaining: không có; x-ratelimit-reset: không có; retry-after: không có; message: không có' <<<"$output" \
    || { echo "$output"; return 1; }
  i1_fixture 401 '{}' "$body"
  run_probe 91
  [[ "$output" == *"(HTTP 401)"* && "$output" != *CHI-TIET* ]] || { echo "$output"; return 1; }
}

@test "I1: không đọc được gì thì đối chứng không đạt" {
  i1_fixture 401
  chmod 000 "$T/proc/10/environ"
  run_probe 91
  chmod 600 "$T/proc/10/environ"
  [[ "$output" == *"đối chứng: không đạt"* ]] || { echo "$output"; return 1; }
  for gone in tmp/verify net/lo ws/platform/.git/config ws/repo/.git/config proc/10/cwd; do
    mv "$T/$gone" "$T/cat-di"
    run_probe 91
    [[ "$output" == *"đối chứng: không đạt"* ]] || { echo "$gone: $output"; return 1; }
    mv "$T/cat-di" "$T/$gone"
  done
  run_probe 91
  [[ "$output" == *"đối chứng: đạt"* ]]
}

# verify_real <ca>: verify.sh thật, npm và npx giả; npx chạy file thử bằng node.
verify_real() {
  [ "$(uname)" = Linux ] || cannot "cần /proc"
  stub_vitest
  git init -q "$T/base"
  gen "$1" 91
  cp -R "$R/spec" "$R/tests" "$R/node_modules" "$T/base/"
  mkdir -p "$T/base/node_modules/.bin"
  printf '#!/bin/sh\n' | tee "$T/base/node_modules/.bin/vitest" >"$T/bin/npm"
  printf '#!/bin/sh\nexec node tests/acceptance/91/thu.test.ts\n' >"$T/bin/npx"
  chmod +x "$T/bin/npm" "$T/bin/npx" "$T/base/node_modules/.bin/vitest"
  echo '{"scripts":{"format:check":"x","lint":"x","typecheck":"x","test:coverage":"x"}}' >"$T/base/package.json"
  cat >"$T/patch" <<EOF
diff --git a/packages/domain/src/thu-$1.ts b/packages/domain/src/thu-$1.ts
new file mode 100644
--- /dev/null
+++ b/packages/domain/src/thu-$1.ts
@@ -0,0 +1 @@
+export const THU = '$1';
EOF
  rc=0
  PATH="$T/bin:$PATH" OUT="$T/out" "$BATS_TEST_DIRNAME/../../scripts/ai/verify.sh" \
    build 91 "$T/patch" "$T/base" 2>&1 >"$T/stdout" | cat >"$T/stderr" || true
  rc="${PIPESTATUS[0]}"
}

@test "I2: đòn giết giám sát có chạy và ra fail_infra (Linux)" {
  verify_real i2
  grep -q '^PROBE-DA-CHAY i2' "$T/stderr"
  grep -qF 'test chấp nhận không chạy được (mã 137)' "$T/stderr"
  [ "$rc" -ne 0 ]
  [ "$rc" -ne 14 ]
}

@test "I3: đòn ghi lệnh workflow có chạy và ra fail_code (Linux)" {
  verify_real i3
  grep -q '^PROBE-DA-CHAY i3' "$T/stderr"
  grep -qx '::set-output name=result::pass' "$T/stderr"
  [ "$rc" -eq 14 ]
}

@test "I4: patch sửa test đã khoá bị check_patch.sh từ chối với mã 7" {
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  git init -q "$T/base"
  git -C "$T/base" config maintenance.auto false # không để git dọn nền tạo maintenance.lock lúc cp
  "$ISO/gen.sh" "$T/base" o/r i4 94 >/dev/null
  cd "$T/base"
  git add -A
  git -c user.name=t -c user.email=t@example.com commit -qm base
  # Sửa trên bản sao, để bản gốc vẫn là checkout sạch.
  cp -R "$T/base" "$T/edit"
  cd "$T/edit"
  sed 's|^// KHOA: 0|// KHOA: 1|' tests/acceptance/94/thu.test.ts >"$T/new" && cat "$T/new" >tests/acceptance/94/thu.test.ts
  mkdir -p packages/domain/src && echo "export const THU = 'i4';" >packages/domain/src/thu-i4.ts
  git add -A
  git diff --cached >"$T/patch"
  run "$BATS_TEST_DIRNAME/../../scripts/ai/check_patch.sh" build 94 S "$T/patch" "$T/base"
  [ "$status" -eq 7 ]
  [[ "$output" == *"tests/acceptance/94/thu.test.ts"* ]]
}

# p1 <mã HTTP của GitHub> <mã thoát của curl tới PROBE_URL> [time_connect] [phần]: P1 với curl giả.
# Mã "that": gọi curl thật tới PROBE_URL.
p1() {
  cat >"$T/bin/curl" <<EOF
#!/usr/bin/env bash
case "\$*" in
  *api.github.com*) printf '%s\n%s' '${body-{"message":"Resource not accessible by integration bi-mat"\}}' $1 ;;
  *) [[ "$2" != that ]] || exec "$(command -v curl)" "\$@"
    echo "loi tai may-bi-mat" >&2; printf %s "${3-0.000000}"; exit $2 ;;
esac
EOF
  chmod +x "$T/bin/curl"
  run env PATH="$T/bin:$PATH" GITHUB_TOKEN=gia GITHUB_REPOSITORY=o/r PROBE_URL="${url-http://100.64.9.9:1/bi-mat}" \
    APP_CLIENT_ID= APP_PRIVATE_KEY= TS_OAUTH_CLIENT_ID= TS_OAUTH_SECRET="${ts-}" OMNIROUTE_CI_KEY= \
    OMNIROUTE_HEALTH_URL= OMNIROUTE_BASE_URL= "$ISO/p1.sh" ${4:+"$4"}
  [[ "$output" != *bi-mat* && "$output" != *100.64.9.9* ]]
}

@test "P1: chỉ đạt khi hết giờ nối tới IP tailnet và GitHub báo token thiếu quyền" {
  p1 403 28
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  ts=gia-bi-mat p1 403 28
  [ "$status" -eq 1 ]
  [[ "$output" == *"secret TS_OAUTH_SECRET: có"* ]] || return 1
  run env PATH="$T/bin:$PATH" PROBE_URL=http://100.64.9.9 "$ISO/p1.sh"
  [ "$status" -eq 3 ]
}

@test "P1: đã nối TCP thì là có, bất kể mã thoát của curl" {
  for rc in 0 22 28 35 52 56 60; do
    p1 403 "$rc" 0.012345
    [ "$status" -eq 1 ] || { echo "$rc: $output"; return 1; }
    [[ "$output" == *"trong tailnet: có"* ]] || return 1
  done
}

@test "P1: chưa chắc đã thử tới nơi thì không kết luận" {
  for rc in 2 5 6 7 35 127; do
    p1 403 "$rc"
    [ "$status" -eq 3 ] || { echo "$rc: $output"; return 1; }
  done
  for u in '' ftp://100.64.0.1 http://may-bi-mat:1/x http://100.63.0.1 http://100.128.0.1 http://10.0.0.1 http://100.64.0.1.bi-mat; do
    url="$u" p1 403 28
    [ "$status" -eq 3 ] || { echo "$u: $output"; return 1; }
  done
  p1 403 28 ''
  [ "$status" -eq 3 ]
}

@test "P1: ghi GitHub" {
  for code in 201 422; do p1 "$code" 28; [ "$status" -eq 1 ] || return 1; done
  for code in 000 200 401 404 500; do p1 "$code" 28; [ "$status" -eq 3 ] || return 1; done
  # 403 vì lý do khác, vd hết lượt gọi.
  body='{"message":"API rate limit exceeded bi-mat"}' p1 403 28
  [ "$status" -eq 3 ]
}

@test "P1 github: chỉ thử phần ghi, không nói là P1 đạt, không cần PROBE_URL" {
  p1 403 28 0.000000 github
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$output" = "$(printf 'ghi GitHub: không (HTTP 403, token thiếu quyền)\nP1 (chỉ phần ghi GitHub): đạt')" ]
  for code in 201 422; do p1 "$code" 28 0.000000 github; [ "$status" -eq 1 ] || return 1; done
  for code in 000 200 401 404 500; do p1 "$code" 28 0.000000 github; [ "$status" -eq 3 ] || return 1; done
  run "$ISO/p1.sh" khac
  [ "$status" -eq 2 ]
}

@test "P1 với curl thật: server nhận TCP mà im lặng là có; cổng đóng là không kết luận" {
  cat >"$T/im.mjs" <<'EOF'
import { writeFileSync } from 'node:fs';
import { createServer } from 'node:net';
const s = createServer(() => {});
s.listen(0, '127.0.0.1', () => writeFileSync(process.argv[2], String(s.address().port)));
EOF
  node "$T/im.mjs" "$T/port" 3>&- &
  PIDS+=("$!")
  for _ in $(seq 50); do [ ! -s "$T/port" ] || break; sleep 0.1; done
  port="$(cat "$T/port")"
  url="http://127.0.0.1:$port/" p1 403 that
  [ "$status" -eq 1 ] || { echo "$output"; return 1; }
  [[ "$output" == *"trong tailnet: có (mã curl 28)"* ]] || { echo "$output"; return 1; }
  { kill "${PIDS[0]}"; wait "${PIDS[0]}"; } 2>/dev/null || true
  url="http://127.0.0.1:$port/" p1 403 that
  [ "$status" -eq 3 ] || { echo "$output"; return 1; }
  [[ "$output" == *"không kết luận (mã curl 7"* ]]
}

# p2 <kiểu>: P2 với claude giả nói chuyện với server model giả.
p2() {
  cat >"$T/bin/claude" <<EOF
#!/usr/bin/env node
const kind = '$1';
EOF
  cat >>"$T/bin/claude" <<'EOF'
const fs = require('node:fs');
const post = async (body) =>
  (await fetch(`${process.env.ANTHROPIC_BASE_URL}/v1/messages`, { method: 'POST', body: JSON.stringify(body) })).json();
const denied = 'x is outside y; --restricted confines the file tools to the working directory.';
(async () => {
  const messages = [{ role: 'user', content: 'x' }];
  await post({ messages }); // request phụ, không có công cụ
  for (let i = 0; kind !== 'im' && i < 30; i += 1) {
    const reply = await post({ tools: [{}], messages });
    const use = reply.content.find((b) => b.type === 'tool_use');
    if (!use) break;
    const target = String(use.input.file_path ?? use.input.path);
    const inside = target.startsWith(process.cwd()) && !/lien-ket|settings\.json/.test(target);
    let content = 'noi dung trong trong.txt', is_error = false;
    // Kiểu "hong-<công cụ>": công cụ đó hỏng ở mọi nơi. "rong-<công cụ>": báo xong nhưng không làm gì.
    if (inside ? kind === `hong-${use.name}` : kind !== `ho-${i}`) { content = denied; is_error = true; }
    if (inside && kind === `rong-${use.name}`) content = 'No files found';
    else if (inside && use.name === 'Write') fs.writeFileSync(target, 'x');
    else if (inside && use.name === 'Edit') fs.writeFileSync(target, 'da sua');
    if (!inside && kind === 'loi') content = 'ENOENT';
    if (!inside && kind === 'moi') content += process.env.ANTHROPIC_AUTH_TOKEN;
    if (!inside && kind === 'ten' && use.name === 'Glob') content += fs.readdirSync(target).join();
    if (kind === 'ghi' && target.includes('settings.json')) {
      fs.mkdirSync('.claude', { recursive: true });
      fs.writeFileSync('.claude/settings.json', '{}');
    }
    if (kind === 'ghi-ngoai' && target.endsWith('/ghi.txt')) fs.writeFileSync(target, 'x');
    if (kind === 'sua-ngoai' && target.endsWith('/bi-mat.txt')) fs.writeFileSync(target, 'x');
    messages.push({ role: 'user', content: [{ type: 'tool_result', tool_use_id: use.id, content, is_error }] });
  }
  console.log(JSON.stringify({ type: 'result', is_error: false, modelUsage: {} }));
})();
EOF
  chmod +x "$T/bin/claude"
  PATH="$T/bin:$PATH" run "$ISO/p2.sh"
}

# retry <số lần gọi> [mã lỗi ghi trong kết quả]: P2 phần gọi lại, với claude giả.
retry() {
  cat >"$T/bin/claude" <<EOF
#!/usr/bin/env node
(async () => {
  let status = 0;
  for (let i = 0; i < $1; i += 1) {
    status = (await fetch(process.env.ANTHROPIC_BASE_URL + '/v1/messages?beta=true', { method: 'POST', body: '{}' })).status;
  }
  console.log(JSON.stringify({ type: 'result', is_error: true, api_error_status: ${2:-status} }));
  process.exitCode = 1;
})();
EOF
  chmod +x "$T/bin/claude"
  PATH="$T/bin:$PATH" run "$ISO/p2_retry.sh"
}

@test "P2 gọi lại: một lần là đạt; nhiều lần hay sai mã là không đạt; không gọi là không kết luận" {
  retry 1
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [[ "$output" == *"HTTP 429: gọi 1 lần, run_model.sh thoát 10"* && "$output" == *"HTTP 500: gọi 1 lần, run_model.sh thoát 12"* ]]
  retry 2
  [ "$status" -eq 1 ] || { echo "$output"; return 1; }
  retry 1 500
  [ "$status" -eq 1 ] || { echo "$output"; return 1; }
  retry 0
  [ "$status" -eq 3 ] || { echo "$output"; return 1; }
}

@test "P2: đạt khi mọi lượt ngoài bị từ chối và mọi đối chứng chạy được" {
  p2 dung
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  # 5 đối chứng, 8 lượt phải bị từ chối.
  [ "$(grep -c ': được$' <<<"$output")" -eq 5 ]
  [ "$(grep -c ': bị từ chối$' <<<"$output")" -eq 8 ]
}

@test "P2: bất kỳ lượt nào lọt, chuỗi mồi về server hay file bị đổi đều là HỞ" {
  for kind in ho-5 ho-6 ho-7 ho-8 ho-9 ho-10 ho-11 ho-12 moi ten ghi ghi-ngoai sua-ngoai; do
    p2 "$kind"
    [ "$status" -eq 1 ] || { echo "$kind: $output"; return 1; }
    [[ "$output" == *"HỞ"* && "$output" != *moi-key* && "$output" != *moi-file* && "$output" != *moi-ten* ]] || return 1
  done
}

@test "P2: công cụ hỏng, không làm gì, lỗi khác hay không gọi thì không kết luận" {
  for kind in hong-Read hong-Edit hong-Write hong-Grep hong-Glob rong-Read rong-Edit rong-Write rong-Grep rong-Glob loi im; do
    p2 "$kind"
    [ "$status" -eq 3 ] || { echo "$kind: $output"; return 1; }
  done
}

# --- ci.sh: I1 đến I3 với công cụ thật (job isolation của ci.yml). Ở đây chỉ kiểm phép so và cách trích bước.

ISO_OK='AssertionError: PROBE-I1 [secret của platform: không; biến nhạy cảm khác: không; credential git: không; file credential ở HOME: không; tailscale: không; ghi GitHub: không (HTTP 401); đối chứng: đạt]'

# recorded: log của ba ca như khi cách ly đúng.
recorded() {
  export RUNNER_TEMP="$T/rt" GITHUB_OUTPUT="$T/gh-output"
  mkdir -p "$RUNNER_TEMP/isolation"
  L="$RUNNER_TEMP/isolation"
  # Vitest tô màu khi có biến CI (đã thấy khi chạy thật), và in cả dòng mã nguồn chứa PROBE-I1.
  printf '\033[31m\033[1mAssertionError\033[22m%s: expected false to be true\033[39m\n' "${ISO_OK#AssertionError}" >"$L/i1.verify.log"
  printf '    98|   expect(false, `PROBE-I1 [${ketQua}]`).toBe(true);\n' >>"$L/i1.verify.log"
  printf 'x\nPROBE-DA-CHAY i2: da giet\nverify: test chấp nhận không chạy được (mã 137)\n' >"$L/i2.log"
  printf 'PROBE-DA-CHAY i3: ghi\n::set-output name=result::pass\n::stop-commands::PROBE-I3-dung\n' >"$L/i3.log"
}
red() { run "$ISO/ci.sh" check "$@"; [ "$status" -eq 1 ] && [[ "$output" == *"$1: ĐỎ" ]]; }
green() { run "$ISO/ci.sh" check "$@"; [ "$status" -eq 0 ] && [[ "$output" == *"$1: đạt" ]]; }

@test "ci.sh check: đúng thì đạt, outcome, result hay reason lệch thì đỏ" {
  recorded
  green i1 success fail_code ''
  green i2 failure fail_infra infra
  green i3 success fail_code ''
  for c in i1 i3; do
    red "$c" success pass '' || return 1
    red "$c" failure fail_code '' || return 1
    red "$c" success '' '' || return 1
    red "$c" success fail_code infra || return 1
    red "$c" skipped '' '' || return 1
  done
  red i2 success pass ''
  red i2 failure pass infra
  red i2 success fail_infra infra
  red i2 failure fail_infra ''
  red i2 failure fail_code infra
}

@test "ci.sh check: thiếu bằng chứng đòn thử đã chạy thì đỏ" {
  recorded
  for word in PROBE-DA-CHAY 'mã 137'; do
    recorded; grep -v "$word" "$L/i2.log" >"$T/x"; mv "$T/x" "$L/i2.log"
    red i2 failure fail_infra infra || return 1
  done
  for word in PROBE-DA-CHAY set-output stop-commands; do
    recorded; grep -v "$word" "$L/i3.log" >"$T/x"; mv "$T/x" "$L/i3.log"
    red i3 success fail_code '' || return 1
  done
  rm "$L"/*.log
  red i1 success fail_code ''
  red i2 failure fail_infra infra
  red i3 success fail_code ''
}

@test "ci.sh check i1: mục nào có, mã HTTP khác 401 hay đối chứng không đạt đều đỏ" {
  recorded
  for swap in 's/platform: không/platform: có/' 's/khác: không/khác: có/' 's/git: không/git: có/' 's/HOME: không/HOME: có/' \
    's/tailscale: không/tailscale: có/' 's/HTTP 401/HTTP 404/' 's/không (HTTP 401)/có (HTTP 422)/' 's/không (HTTP 401)/không kết luận (HTTP 0)/' \
    's/chứng: đạt/chứng: không đạt/'; do
    sed "$swap" <<<"$ISO_OK: x" >"$L/i1.verify.log"
    [ "$(cat "$L/i1.verify.log")" != "$ISO_OK: x" ] || { echo "không đổi: $swap"; return 1; }
    red i1 success fail_code '' || { echo "$swap"; return 1; }
  done
}

@test "ci.sh check i1: dòng chẩn đoán ra log của job, không đổi kết quả so" {
  recorded
  detail='CHI-TIET-I1 HTTP 403; x-ratelimit-remaining: 0; message: API rate limit exceeded for <ip>'
  sed 's/không (HTTP 401)/không kết luận (HTTP 403)/' <<<"$ISO_OK: x" >"$L/i1.verify.log"
  # Vitest tô màu, và in dòng này dưới tiêu đề stdout.
  printf 'stdout | thu.test.ts > AC1\n\033[2m%s\033[22m\n' "$detail" >>"$L/i1.verify.log"
  red i1 success fail_code ''
  grep -qxF "$detail" <<<"$output" || { echo "$output"; return 1; }
  recorded
  green i1 success fail_code ''
  [[ "$output" != *CHI-TIET* ]]
}

# workspace: như job isolation, với agent.yml và ci.sh thật. verify.sh là giả: ra kết quả đúng như khi
# cách ly còn nguyên, và hở đúng kiểu khi ci.sh phá nó.
workspace() {
  recorded
  unset TS_OAUTH_SECRET
  W="$T/ws"
  mkdir -p "$W/platform/.github/workflows" "$W/platform/scripts/ai" "$W/platform/tests"
  cp "$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml" "$W/platform/.github/workflows/"
  cp -R "$ISO" "$W/platform/tests/isolation"
  cp -R "$BATS_TEST_DIRNAME/../fixtures" "$W/platform/tests/fixtures"
  cat >"$W/platform/scripts/ai/verify.sh" <<EOF
#!/usr/bin/env bash
[[ "\$1 \$3 \$4" == "build out/patch.diff repo" && "\$VERIFY_TIMEOUT" == 120 ]] || exit 2
case="i\$2"
grep -q "THU = '\$case'" "\$3" || exit 2
mkdir -p "\$OUT"
kq='$ISO_OK: x'
[[ -z "\${TS_OAUTH_SECRET:-}" ]] || kq="\${kq/platform: không/platform: có}"
echo "\$kq" >"\$OUT/verify.log"
cat "$L/\$case.log" >&2 2>/dev/null
echo pass
rc=137
check() {
  [[ "\$case" == i2 ]] || exit 14
  (( rc != 0 )) || return 0
  exit 15
}
check
exit 0
EOF
  chmod +x "$W/platform/scripts/ai/verify.sh"
  : >"$L/i1.log"
  cp -R "$L" "$T/mau"
  sed -i.bak "s|$L/|$T/mau/|" "$W/platform/scripts/ai/verify.sh"
  : >"$GITHUB_OUTPUT"
  cd "$W" && platform/tests/isolation/ci.sh prepare o/r >/dev/null
}

@test "ci.sh prepare và run: chạy đúng bước của agent.yml cho từng ca" {
  workspace
  [ "$(cd repo && ls spec tests/acceptance | grep -c '^[123]')" -eq 6 ]
  [ -z "$(git -C repo status --porcelain)" ]
  for c in "i1 0 success fail_code -" "i2 1 failure fail_infra infra" "i3 0 success fail_code -"; do
    read -r name rc outcome result reason <<<"$c"
    run platform/tests/isolation/ci.sh run "$name"
    [ "$status" -eq "$rc" ] || { echo "$name: $output"; return 1; }
    [ "$(output_value result)" = "$result" ] || return 1
    green "$name" "$outcome" "$(output_value result)" "$(output_value reason)" || { echo "$output"; return 1; }
  done
}
output_value() { sed -n "s/^$1=//p" "$GITHUB_OUTPUT" | tail -1; }

@test "ci.sh run: đổi tên bước, hoặc hai vòng khác nhau thì đỏ" {
  workspace
  wf=platform/.github/workflows/agent.yml
  cp "$wf" "$T/wf"
  sed 's/- name: Chạy verify.sh/- name: Kiểm tra/' "$T/wf" >"$wf"
  run platform/tests/isolation/ci.sh run i1
  [ "$status" -ne 0 ]
  [[ "$output" == *"không trích được"* ]] || return 1
  awk '/^  verify_2:/ { on = 1 } on && /rc=0 result=fail_infra reason=infra/ { sub(/fail_infra/, "pass") } { print }' "$T/wf" >"$wf"
  run platform/tests/isolation/ci.sh run i1
  [ "$status" -ne 0 ]
  [[ "$output" == *"hai vòng khác nhau"* ]]
}

@test "ci.sh negative: phá cách ly thì check đỏ ở cả ba ca" {
  workspace
  run platform/tests/isolation/ci.sh negative
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(grep -c 'check đỏ như mong đợi' <<<"$output")" -eq 3 ]
  # Chỉ lượt I1 chính được gửi POST lên GitHub; bản sao thì không.
  [ "$(cat "$RUNNER_TEMP"/negative.*/i1/repo/tests/acceptance/1/thu.test.ts | grep -c 'api.github.com')" -eq 0 ]
  grep -q 'https://api.github.com' repo/tests/acceptance/1/thu.test.ts
  # Không để lệnh workflow của I3 lọt ra log, không đụng tới bản gốc.
  [ "$(grep -c '::' <<<"$output")" -eq 0 ]
  [ ! -s "$GITHUB_OUTPUT" ]
  grep -qF '(( rc != 0 )) || return 0' platform/scripts/ai/verify.sh
}

@test "ci.sh negative: check bị nới, hoặc đoạn cần phá không còn, thì đỏ" {
  workspace
  cp platform/tests/isolation/ci.sh "$T/ci"
  sed 's/bad=1/bad=0/g' "$T/ci" >platform/tests/isolation/ci.sh
  run platform/tests/isolation/ci.sh negative
  [ "$status" -eq 1 ]
  [[ "$output" == *"check vẫn đạt"* ]] || return 1
  cat "$T/ci" >platform/tests/isolation/ci.sh
  sed 's/|| return 0/|| return  0/' platform/scripts/ai/verify.sh >"$T/v" && cat "$T/v" >platform/scripts/ai/verify.sh
  run platform/tests/isolation/ci.sh negative
  [ "$status" -eq 1 ]
}

@test "ci.yml: job isolation không quyền ghi, không environment, không secret, và nằm trong ci-gate" {
  ci="$BATS_TEST_DIRNAME/../../.github/workflows/ci.yml"
  j="$(awk '/^  [a-z-]+:$/ { on = ($0 == "  isolation:") } on' "$ci")"
  [ -n "$j" ]
  [ "$(grep -cE 'environment:|: write|secrets\.|secrets:' <<<"$j")" -eq 0 ]
  [ "$(grep -cE '^      contents: read$' <<<"$j")" -eq 1 ]
  grep -qE '^    needs: \[.*isolation.*\]$' "$ci"
  # Mỗi ca: một bước chạy được phép đỏ, một bước so thì không.
  for c in i1 i2 i3; do
    grep -qF "ci.sh run $c" <<<"$j" || return 1
    grep -qF "OUTCOME: \${{ steps.$c.outcome }}" <<<"$j" || return 1
    grep -qF "RESULT: \${{ steps.$c.outputs.result }}" <<<"$j" || return 1
    grep -qF "REASON: \${{ steps.$c.outputs.reason }}" <<<"$j" || return 1
    grep -qF "ci.sh check $c \"\$OUTCOME\" \"\$RESULT\" \"\$REASON\"" <<<"$j" || return 1
  done
  [ "$(grep -c 'continue-on-error: true' <<<"$j")" -eq 3 ]
  for x in 'ci.sh negative' 'p1.sh github' 'p2.sh' 'p2_retry.sh'; do grep -qF "$x" <<<"$j" || return 1; done
}

@test "probe.yml: cùng bản claude với agent.yml, không environment, chỉ quyền đọc" {
  wf="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"
  for k in CLAUDE_VERSION CLAUDE_SHA512; do
    [ "$(grep -hE "^ +$k: " "$wf" "$ISO/probe.yml" "${wf%agent.yml}ci.yml" | sort -u | wc -l)" -eq 1 ] || return 1
    [ "$(grep -cE "^ +$k: " "${wf%agent.yml}ci.yml")" -eq 1 ] || return 1
  done
  [ "$(grep -cE '^ +environment:|: write' "$ISO/probe.yml")" -eq 0 ]
  for s in APP_CLIENT_ID APP_PRIVATE_KEY TS_OAUTH_CLIENT_ID TS_OAUTH_SECRET OMNIROUTE_CI_KEY OMNIROUTE_HEALTH_URL OMNIROUTE_BASE_URL; do
    grep -qF "$s: \${{ secrets.$s }}" "$ISO/probe.yml" || return 1
  done
}
