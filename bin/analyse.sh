#!/bin/bash
# Reads data/dataset.csv and writes the findings to data/findings.json.
# Run from the repository root, without arguments.
set -e

tmp=$(mktemp data/.findings.XXXXXX)
trap 'rm -f "$tmp"' EXIT

jq -eRn '
    def average: if length == 0 then null else add / length end;

    def rounded_average: average | if . == null then null else round end;

    # Pearson r for Steam players and the chosen Twitch metric.
    def pearson(metric):
        (map(.steam) | average) as $x
        | (map(metric) | average) as $y
        | (map((.steam - $x) * (.steam - $x)) | add) as $xx
        | (map((metric - $y) * (metric - $y)) | add) as $yy
        | if length < 2 or $xx == 0 or $yy == 0 then null
          else (map((.steam - $x) * (metric - $y)) | add)
               / (($xx * $yy) | sqrt) * 100 | round / 100
          end;

    # normalise.sh emits a fixed game name without commas and numeric counts.
    [inputs | gsub("\""; "") | split(",")][1:] as $rows

    # Same UTC start as bin/gaps.sh. Keep the original CSV intact.
    | $rows | map(select(.[0][0:19] >= "2026-12-02T20:00:00")) as $scheduled

    # Keep only samples where both Steam and Twitch were measured
    | ($scheduled
       | map(select(.[2] != "" and .[3] != "")
             | {hour: .[0][11:13],
                steam: (.[2] | tonumber),
                twitch: (.[3] | tonumber),
                streams: (if .[4] == "" then null else .[4] | tonumber end)})) as $samples

    | ($samples | map(select(.streams != null))) as $with_streams

    # The averages for each hour of the day
    | ($samples | group_by(.hour)
       | map({hour_utc: .[0].hour,
              paired_samples: length,
              steam_average: (map(.steam) | average),
              twitch_average: (map(.twitch) | average),
              stream_average: (map(.streams | select(. != null)) | rounded_average)})) as $by_hour

    | {
        research_question: "How closely does Twitch live-stream viewership reflect Steam player activity?",
        total_samples: ($rows | length),
        excluded_manual_samples: (($rows | length) - ($scheduled | length)),
        excluded_incomplete_samples: (($scheduled | length) - ($samples | length)),
        paired_samples: ($samples | length),
        stream_samples: ($with_streams | length),
        correlation: ($samples | pearson(.twitch)),
        steam_stream_correlation: ($with_streams | pearson(.streams)),
        stream_average: ($with_streams | map(.streams) | rounded_average),
        steam_average: ($samples | map(.steam) | rounded_average),
        twitch_average: ($samples | map(.twitch) | rounded_average),
        steam_peak_hour_utc: ($by_hour | max_by(.steam_average) | .hour_utc),
        twitch_peak_hour_utc: ($by_hour | max_by(.twitch_average) | .hour_utc),
        by_hour: ($by_hour | map(.steam_average |= round | .twitch_average |= round))
      }
' data/dataset.csv > "$tmp"

# Publish only after jq has produced a complete result.
mv "$tmp" data/findings.json
