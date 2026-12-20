#!/bin/bash
# Rebuilds data/dataset.csv from every file in raw/: one row per file, sorted by time.
# No arguments. Run from the repository root.
set -e -o pipefail

mkdir -p data
rm -f data/dataset.csv
trap 'rm -f data/dataset.csv' ERR

echo 'collected_at_utc,game_name,steam_player_count,twitch_viewer_count,twitch_stream_count' > data/dataset.csv

# A source that failed is null in the raw file and becomes an empty cell.
# raw/2026-11-21/1231.json spells the stream id "strem_id", so both names are accepted.
for file in raw/*/*.json
do
    jq -er '
        # Extract the Steam player count.
        def steam_players:
            if .steam.response.result == 1 then
                .steam.response.player_count
            else
                null
            end;

        # Calculate Twitch viewers and streams.
        def twitch_totals:
            if .twitch_stream_pages == null then
                [null, null]
            else
                [.twitch_stream_pages[].data[]]
                | unique_by(.id // .strem_id)
                | [(map(.viewer_count) | add // 0), length]
            end;

        # Combine the results into one CSV row.
        ([.retrieval_started_utc, .game_name, steam_players]
        + twitch_totals)
        | @csv
    ' "$file"
done | LC_ALL=C sort >> data/dataset.csv
