#!/bin/bash
# Reads data/dataset.csv and writes the findings to data/findings.json.
# Run from the repository root, without arguments.
set -e

jq -Rn '
    # Split each line into columns and skip the header
    [inputs | gsub("\""; "") | split(",")][1:]

    # Keep only samples where both Steam and Twitch were measured
    | map(select(.[2] != "" and .[3] != "")
          | {hour: .[0][11:13], steam: (.[2] | tonumber), twitch: (.[3] | tonumber)}) as $samples

    # The averages of the two sources
    | ($samples | map(.steam) | add / length) as $steam_avg
    | ($samples | map(.twitch) | add / length) as $twitch_avg

    # The averages for each hour of the day
    | ($samples | group_by(.hour)
       | map({hour_utc: .[0].hour,
              steam_average: (map(.steam) | add / length | round),
              twitch_average: (map(.twitch) | add / length | round)})) as $by_hour

    # Correlation: close to 1 = the two sources rise and fall together
    | ($samples | map((.steam - $steam_avg) * (.twitch - $twitch_avg)) | add) as $both
    | ($samples | map((.steam - $steam_avg) * (.steam - $steam_avg)) | add) as $steam_var
    | ($samples | map((.twitch - $twitch_avg) * (.twitch - $twitch_avg)) | add) as $twitch_var

    | {
        research_question: "How closely does Twitch live-stream viewership reflect Steam player activity?",
        samples: ($samples | length),
        correlation: ($both / (($steam_var * $twitch_var) | sqrt) * 100 | round / 100),
        steam_average: ($steam_avg | round),
        twitch_average: ($twitch_avg | round),
        steam_peak_hour_utc: ($by_hour | max_by(.steam_average) | .hour_utc),
        twitch_peak_hour_utc: ($by_hour | max_by(.twitch_average) | .hour_utc),
        by_hour: $by_hour
      }
' data/dataset.csv > data/findings.json
