T="$FAKE_GH_STATE"; L="$T/labels/7"
del() { grep -vxF "$1" "$L" >"$L.t"; mv "$L.t" "$L"; }
d=$(cat "$T/done_steps" 2>/dev/null || echo 0); read -ra P <<<"$SCHED"
while (( d < ${#P[@]} && P[d] <= $1 )); do
  case "$KIND$d" in
    F0) rm -f "$T/refs/locks_ai" ;;
    F1) echo ai:done >>"$L" ;;
    F2) del ai:running; del ai:failed ;;
    R0) echo ai:plan >>"$L"
        if [[ -f "$T/refs/locks_ai" ]]; then del ai:plan; echo busy >"$T/busy"
        else echo '{"sha":"moi","tree":{"sha":"tree0"},"message":"{\"run_id\":\"222\",\"issue\":7,\"mode\":\"plan\",\"started_at\":9999,\"ttl\":3000}"}' >"$T/commits/moi"; echo moi >"$T/refs/locks_ai"; fi ;;
    R1) [[ -f "$T/busy" ]] || { del ai:done; del ai:failed; del ai:plan; } ;;
    R2) [[ -f "$T/busy" ]] || echo ai:running >>"$L" ;;
    G0) echo ai:plan >>"$L" ;;
    G1) if [[ -f "$T/refs/locks_ai" ]]; then del ai:plan; echo busy >"$T/busy"
        else echo '{"sha":"moi","tree":{"sha":"tree0"},"message":"{\"run_id\":\"222\",\"issue\":7,\"mode\":\"plan\",\"started_at\":9999,\"ttl\":3000}"}' >"$T/commits/moi"; echo moi >"$T/refs/locks_ai"; fi ;;
    G2) [[ -f "$T/busy" ]] || { del ai:done; del ai:failed; del ai:plan; } ;;
    G3) [[ -f "$T/busy" ]] || echo ai:running >>"$L" ;;
    X0) if [[ -f "$T/refs/locks_ai" ]]; then rm "$T/refs/locks_ai"; echo 1 >"$T/own"; fi; echo "in_progress 2" >"$T/runs/111" ;;
    X1) [[ ! -f "$T/own" ]] || echo ai:done >>"$L" ;;
    X2) [[ ! -f "$T/own" ]] || { del ai:running; del ai:failed; } ;;
  esac
  d=$((d+1)); echo $d >"$T/done_steps"
done
