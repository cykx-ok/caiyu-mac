#!/bin/bash
# Continuous regression soak for the built app. Isolated diagnostic modes only:
# no user pond, clipboard, window titles, Wi-Fi names or preferences are read.
set -u
cd "$(dirname "$0")/.."
duration="${1:-7200}"
out="${2:-build/soak-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$out"
app="build/菜鱼 Mac 小助手.app/Contents/MacOS/Caiyu"
log="$out/soak.log"
if [[ ! -x "$app" ]]; then
    echo "Missing app binary: $app" >&2
    exit 2
fi
commit="$(git rev-parse HEAD 2>/dev/null || echo unknown)"
sha="$(shasum -a 256 "$app" | awk '{print $1}')"
start="$(date +%s)"
echo "SOAK_START at=$(date -u +%FT%TZ) duration=${duration}s commit=$commit binary_sha256=$sha" | tee -a "$log"
pass=0
fail=0
iter=0
while :; do
    now="$(date +%s)"
    elapsed=$((now - start))
    if (( elapsed >= duration )); then break; fi
    iter=$((iter + 1))
    case $((iter % 3)) in
        1) label="full-check"; args=(--check) ;;
        2) label="activity-only"; args=(--check --activity-only) ;;
        0) label="pond-check"; args=(--pond-check) ;;
    esac
    t0="$(date +%s)"
    outfile="$out/iter-$(printf '%03d' "$iter")-$label.log"
    perl -e 'alarm shift; exec @ARGV' 180 "$app" "${args[@]}" > "$outfile" 2>&1
    code=$?
    t1="$(date +%s)"
    elapsed=$((t1 - start))
    if (( code == 0 )) && [[ -s "$outfile" ]]; then
        pass=$((pass + 1)); status=PASS
    else
        fail=$((fail + 1)); status=FAIL
    fi
    printf '%s iter=%d %-14s %s code=%d took=%ds elapsed=%ds\n' "$(date -u +%FT%TZ)" "$iter" "$label" "$status" "$code" "$((t1 - t0))" "$elapsed" | tee -a "$log"
    if [[ "$status" == "FAIL" ]]; then
        tail -8 "$outfile" | sed 's/^/  | /' >> "$log"
    fi
    # Keep a short pacing gap, interrupted at the deadline.
    for _ in 1 2 3 4 5; do
        if (( $(date +%s) - start >= duration )); then break; fi
        sleep 4
    done
done
end="$(date +%s)"
echo "SOAK_END at=$(date -u +%FT%TZ) elapsed=$((end - start))s passes=$pass failures=$fail iterations=$iter commit=$commit binary_sha256=$sha" | tee -a "$log"
printf '{\n  "commit": "%s",\n  "binary_sha256": "%s",\n  "start_epoch": %s,\n  "end_epoch": %s,\n  "elapsed_seconds": %s,\n  "iterations": %s,\n  "passes": %s,\n  "failures": %s\n}\n' \
    "$commit" "$sha" "$start" "$end" "$((end - start))" "$iter" "$pass" "$fail" > "$out/result.json"
(( fail == 0 ))
