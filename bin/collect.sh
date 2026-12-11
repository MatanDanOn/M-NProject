#!/bin/bash
set +x
set -e -o pipefail   # Stop if a command fails, including curl in a pipeline.
umask 077

# Exit codes:
#   0 = complete snapshot saved (Steam and Twitch both succeeded)
#   2 = partial snapshot saved (one source failed and is stored as null)
#   1 = no snapshot saved (both sources failed, or the file could not be published)

credentials=${TWITCH_CREDENTIALS_FILE:-"$HOME/.secrets/twitch-credentials.json"}

# Polite identification for the API owners (sent with every request).
user_agent="M-NProject/1.0 (Nitzan Gavish; nitzan.gavish@post.runi.ac.il; +https://github.com/MatanDanOn/M-NProject) curl"

# fetch OUTPUT_FILE [curl arguments...]
# Saves the response body to OUTPUT_FILE and succeeds only if the HTTP response code is 200.
# curl retries temporary errors (timeouts, HTTP 429/5xx) up to 3 times, 5 seconds apart.
# No new retry starts after 60 seconds; each single attempt is limited to 30 seconds (--max-time 30).
fetch() {
    local out=$1
    shift
    local code
    code=$(curl -q -fsS --retry 3 --retry-delay 5 --retry-max-time 60 --max-time 30 \
        --user-agent "$user_agent" --output "$out" --write-out '%{http_code}' "$@") || return 1
    if [ "$code" != 200 ]; then
        echo "Expected HTTP 200 but got $code." >&2
        return 1
    fi
}

# Work in a temporary folder. Nothing reaches raw/ until the snapshot is finished.
work=$(mktemp -d .collect.XXXXXX)
trap 'rm -rf "$work"' EXIT
start=$(date -u +%Y-%m-%dT%H:%M:%SZ)

# Each source runs in its own subshell with "set -e", so any failure stops only that source.
# "set +e" around it lets the main script read the result instead of stopping.

# 1. Steam: current player count.
set +e
(
    set -e -o pipefail
    fetch "$work/steam_response" 'https://api.steampowered.com/ISteamUserStats/GetNumberOfCurrentPlayers/v1/?appid=413150'
    jq -es 'first | select(.response.result == 1 and (.response.player_count | type == "number"))' "$work/steam_response" > "$work/steam"
)
steam_rc=$?
set -e
if [ "$steam_rc" -eq 0 ]; then
    steam_status=ok
else
    steam_status=failed
    echo 'Steam failed; saving steam as null.' >&2
    echo null > "$work/steam"
fi

# 2. Twitch: log in, then get all live streams, one page at a time.
# If any step fails, even halfway through the pages, all Twitch pages are discarded.
set +e
(
    set -e -o pipefail
    client=$(jq -er '.client_id' "$credentials")
    jq -jr '"client_id=\(.client_id|@uri)&client_secret=\(.client_secret|@uri)&grant_type=client_credentials"' "$credentials" |
        fetch "$work/token_response" --data-binary @- https://id.twitch.tv/oauth2/token
    token=$(jq -er '.access_token' "$work/token_response")


    streams='https://api.twitch.tv/helix/streams?game_id=490744&first=100'
    url=$streams
    touch "$work/cursors"
    while true; do
            printf 'Client-Id: %s\nAuthorization: Bearer %s\n' "$client" "$token" |
                fetch "$work/page" --header @- "$url"

        jq -es 'first | select((.data | type == "array") and (.pagination | type == "object"))
            | select(all(.data[]; (.id | type == "string") and (.viewer_count | type == "number")
                and (.language | type == "string") and (.tags | type == "array" or type == "null")))
            | {data: [.data[] | {id, viewer_count, language, tags}]}' "$work/page" >> "$work/pages"

        cursor=$(jq -r '.pagination.cursor // empty | @uri' "$work/page")
        if [ -z "$cursor" ]; then break; fi
        if grep -Fxq -- "$cursor" "$work/cursors"; then echo 'Twitch repeated a page cursor.' >&2; exit 1; fi
        echo "$cursor" >> "$work/cursors"
        url="$streams&after=$cursor"
    done

    jq -s '.' "$work/pages" > "$work/twitch"   # All pages as one JSON array.
)
twitch_rc=$?
set -e
if [ "$twitch_rc" -eq 0 ]; then
    twitch_status=ok
else
    twitch_status=failed
    echo 'Twitch failed; discarding any Twitch pages and saving twitch as null.' >&2
    echo null > "$work/twitch"
fi

# 3. Decide the collection status.
if [ "$steam_status" = ok ] && [ "$twitch_status" = ok ]; then
    collection_status=complete
elif [ "$steam_status" = ok ] || [ "$twitch_status" = ok ]; then
    collection_status=partial
else
    echo "$start: both Steam and Twitch failed; no snapshot saved." >&2
    exit 1
fi

# 4. Combine everything into one JSON snapshot.
jq -cn --arg start "$start" --arg finished "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg status "$collection_status" --arg steam_status "$steam_status" --arg twitch_status "$twitch_status" \
    --slurpfile steam "$work/steam" --slurpfile twitch "$work/twitch" \
    '{retrieval_started_utc: $start, retrieval_finished_utc: $finished,
      collection_status: $status,
      source_status: {steam: $steam_status, twitch: $twitch_status},
      game_name: "Stardew Valley", steam_app_id: 413150, twitch_game_id: "490744",
      steam: $steam[0], twitch_stream_pages: $twitch[0]}' > "$work/snapshot"

# 5. Check the finished snapshot while it is still outside raw/: not empty and valid JSON.
if [ ! -s "$work/snapshot" ] || ! jq -e 'type == "object" and has("collection_status")' "$work/snapshot" > /dev/null; then
    echo "$start: the snapshot is empty or not valid JSON; nothing saved." >&2
    exit 1
fi

# 6. Move it to raw/YYYY-MM-DD/HHMM.json (UTC), only if this filename is free.
folder="raw/${start:0:10}"
file="$folder/${start:11:2}${start:14:2}.json"
mkdir -p "$folder"

{
    flock -x 9 || exit 1
    if ! mv -n -- "$work/snapshot" "$file" || [ -e "$work/snapshot" ]; then
        echo "Could not publish $file without overwriting." >&2
        exit 1
    fi
} 9>>".collect.lock"

if [ "$collection_status" = complete ]; then
    echo "Saved $file"
else
    echo "Saved partial $file (steam: $steam_status, twitch: $twitch_status)" >&2
    exit 2
fi
