#!/usr/bin/env bats
@test "TTL du cho hai vong agent va verify, cong 10 phut du" {
  f="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"
  t() { awk -v j="  $1:" '$0==j {in_job=1; next} /^  [a-z_0-9]+:$/ {in_job=0} in_job && /timeout-minutes:/ {print $2; exit}' "$f"; }
  need=$(( ( $(t gate) + 2 * ($(t agent) + $(t verify)) + $(t publish) + $(t finalize) + 10 ) * 60 ))
  ttl="$(sed -nE 's/^  LOCK_TTL_SECONDS: "([0-9]+)"$/\1/p' "$f")"
  [ "$ttl" -ge "$need" ]
}
