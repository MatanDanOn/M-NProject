#!/bin/bash
# Run from the project root. All inputs and outputs stay in a temporary directory.
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp bin/analyse.sh "$work/"
cd "$work"
mkdir data
header='collected_at_utc,game_name,steam_player_count,twitch_viewer_count,twitch_stream_count'
check() {
    bash analyse.sh
    jq -e "$1" data/findings.json >/dev/null
}

echo "$header" > data/dataset.csv
check '.correlation == null and .by_hour == [] and .steam_peak_hour_utc == null'
cat >> data/dataset.csv <<'CSV'
"2026-11-20T17:00:00+00:00","Stardew Valley",999,999,99
"2026-12-02T20:00:01Z","Stardew Valley",100,,
"2026-12-02T22:00:01Z","Stardew Valley",,5,1
CSV
check '.paired_samples == 0 and .steam_average == null'
echo '"2026-12-03T00:00:01Z","Stardew Valley",100,0,0' >> data/dataset.csv
check '.correlation == null and .stream_average == 0 and .paired_samples == 1'
echo '"2026-12-03T02:00:01Z","Stardew Valley",100,20,2' >> data/dataset.csv
check '.correlation == null and .twitch_average == 10'
cat >> data/dataset.csv <<'CSV'
"2026-12-04T00:00:01Z","Stardew Valley",100,10,1
"2026-12-05T00:00:01Z","Stardew Valley",101,10,1
CSV
check '.total_samples == 7 and .excluded_manual_samples == 1 and
       .excluded_incomplete_samples == 2 and .paired_samples == 4 and
       .by_hour[0].paired_samples == 3 and .steam_peak_hour_utc == "00" and
       .twitch_peak_hour_utc == "02" and .correlation == 0'
echo "$header" > data/dataset.csv
cat >> data/dataset.csv <<'CSV'
"2026-12-02T20:00:00Z","Stardew Valley",10,20,1
"2026-12-02T22:00:00Z","Stardew Valley",20,10,2
CSV
check '.correlation == -1 and .steam_stream_correlation == 1 and .stream_samples == 2'
cp data/findings.json previous.json
echo '"2026-12-03T00:00:00Z","Stardew Valley",bad,10,1' >> data/dataset.csv
if bash analyse.sh 2>/dev/null; then exit 1; fi
cmp previous.json data/findings.json
echo "Analysis checks passed"
