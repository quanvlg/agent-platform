#!/usr/bin/env bats
ROOT="$BATS_TEST_DIRNAME/../.."
@test "mau truyen du secret ma workflow dung chung khai bao" {
  for wf in agent janitor; do
    need="$(grep -oE 'secrets\.[A-Z_]+' "$ROOT/.github/workflows/$wf.yml" | sort -u)"
    have="$(grep -oE 'secrets\.[A-Z_]+' "$ROOT/bootstrap/product/.github/workflows/$wf.yml" | sort -u)"
    [ -n "$need" ]
    [ "$need" = "$have" ]
  done
}
