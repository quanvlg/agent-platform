#!/usr/bin/env bats
# Thời gian trong agent.yml: khoá phải sống lâu hơn cả run, verify phải kịp tự báo hết giờ.

setup() { WF="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"; }

# "<job> <timeout của job>" cho mọi job; job không đặt timeout thì chỉ có tên.
job_timeouts() {
  awk '/^jobs:$/ {on=1; next} !on {next}
    /^  [a-z_0-9]+:$/ {if (j) print j, t; j=$1; t=""}
    /^    timeout-minutes: [0-9]+$/ {t=$2}
    END {print j, t}' "$WF"
}

@test "LOCK_TTL_SECONDS đủ cho mọi job chạy nối tiếp, cộng 10 phút dư" {
  [ "$(job_timeouts | wc -l | tr -d ' ')" -ge 7 ]
  # Job không đặt timeout thì mặc định của GitHub là 360 phút.
  [ "$(job_timeouts | awk 'NF != 2' | wc -l | tr -d ' ')" = 0 ]
  need="$(job_timeouts | awk '{s += $2} END {print (s + 10) * 60}')"
  ttl="$(sed -nE 's/^  LOCK_TTL_SECONDS: "([0-9]+)"$/\1/p' "$WF")"
  [ "$ttl" -ge "$need" ]
}

# verify.sh build trên repo có cả TS và Python chạy tối đa 10 lệnh; mỗi lệnh thêm tới 10 giây để dừng.
# Job hết giờ trước thì kết quả là cancelled, không phải fail_infra.
@test "job verify đủ cho 10 lệnh hết giờ, bước cài đặt và 3 phút cho việc còn lại" {
  for j in verify_1 verify_2; do
    block="$(awk -v j="  $j:" '$0==j {on=1; next} /^  [a-z_0-9]+:$/ {on=0} on' "$WF")"
    job="$(sed -nE 's/^    timeout-minutes: ([0-9]+)$/\1/p' <<<"$block")"
    setup="$(awk '/^      - name: Cài thư viện$/ {on=1; next} /^      - / {on=0} on && /timeout-minutes:/ {print $2}' <<<"$block")"
    limit="$(sed -nE 's/^          VERIFY_TIMEOUT: "([0-9]+)"$/\1/p' <<<"$block")"
    [ -n "$job" ] && [ -n "$setup" ] && [ -n "$limit" ] || return 1
    [ $(( 10 * (limit + 10) + (setup + 3) * 60 )) -le $(( job * 60 )) ] || return 1
  done
}
