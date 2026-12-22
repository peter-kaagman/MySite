#!/usr/bin/env bash
set -euo pipefail

BASE_URL="https://mysite.prjv.nl/article"
USER_AGENT="MySite-Benchmark/1.0"
RUNS=20
DELAY=2

articles=(
    "why_i_moved_from_k3s_to_talos"
    "observability_sqlite_en_de_verkeerde_verdachte"
    "nog_even_over_sqlite"
    "from_distribution_lists_to_a_rule_evaluation_engine"
    "van_bilbowashere_tot_json_ld"
)

total=$((RUNS * ${#articles[@]}))
count=0

echo "Start: $(date -Is)"

for ((run=1; run<=RUNS; run++)); do
    for article in "${articles[@]}"; do
        ((++count))

        printf '[%3d/%3d] ' "$count" "$total"

        curl --silent --show-error \
            --connect-timeout 5 \
            --max-time 30 \
            --user-agent "$USER_AGENT" \
            --output /dev/null \
            --write-out '%{http_code} | TTFB: %{time_starttransfer}s | Total: %{time_total}s | ' \
            "$BASE_URL/$article"

        echo "$article"

        sleep "$DELAY"
    done
done

echo "End: $(date -Is)"
