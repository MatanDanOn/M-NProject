# SOURCE.md — Steam players vs. Twitch viewers (*Stardew Valley*)

## i. Approved data source

| Property | Steam Web API | Twitch API (Helix) |
|---|---|---|
| Name | `ISteamUserStats/GetNumberOfCurrentPlayers` | `Get Streams` (plus `Get Games` for the game-ID lookup) |
| URL | `https://api.steampowered.com/ISteamUserStats/GetNumberOfCurrentPlayers/v1/?appid=413150` | `https://api.twitch.tv/helix/streams?game_id=490744&first=100` (lookup: `https://api.twitch.tv/helix/games?name=Stardew%20Valley`) |
| Data format | JSON | JSON (paginated, up to 100 streams per page) |
| Key / username required | No | Yes: a free Twitch developer application (Client ID + Client Secret) and an app access token (client-credentials flow). Credentials are stored outside the repository with `chmod 600`. |
| License / terms | [Steam Web API Terms of Use](https://steamcommunity.com/dev/apiterms); limited to 100,000 calls per day | [Twitch Developer Services Agreement](https://legal.twitch.com/legal/developer-agreement); rate-limited per minute ([Twitch API rate limits](https://dev.twitch.tv/docs/api/guide/#twitch-rate-limits)) |
| Collection frequency | Every 2 hours (12 collections per day) | Every 2 hours, in the same collection as Steam |

`413150` is the Steam app ID and `490744` is the Twitch game ID of *Stardew Valley*.

A collection makes 1 Steam request and, on Twitch, 1 login (app access token) request plus one request per stream page (2 pages in the current sample). The game ID is fixed in `collect.sh`, so the game lookup is not repeated. Retries of failed requests add at most 3 requests each. At 12 collections per day, this is far below both rate limits.

`cron` has run `bin/collect.sh` on the course server (`0 */2 * * *`) since 2026-12-02 20:00 UTC. `bin/gaps.sh` expects one file for every scheduled run from that time on.

## ii. What is collected

Each collection is saved as one JSON file under `raw/YYYY-mm-dd/HHMM.json` (UTC). The file contains:

- **Steam:** the number of players currently in *Stardew Valley* (`player_count`) and a result flag (`result`).
- **Twitch:** every live *Stardew Valley* stream at collection time, across all pages (`twitch_stream_pages`). For each stream we keep `id`, `viewer_count`, `language` and `tags`.
- **Metadata added by our collection:** retrieval start/end time (UTC), game name, Steam app ID and Twitch game ID.
- **Collection status (added by our collection):**
  - `collection_status`: `complete` if both sources succeeded, `partial` if exactly one source failed.
  - `source_status`: `{"steam": "ok" | "failed", "twitch": "ok" | "failed"}`.

**When a source fails** (`bin/collect.sh`):

- Each source is collected independently. Temporary errors (timeouts, HTTP 429/5xx) are retried by `curl` up to 3 times, 5 seconds apart. Each request is limited to 30 seconds (`--max-time 30`).
- Every request identifies the project with a User-Agent (`M-NProject/1.0`, Nitzan's university email and the repository link). A response is used only if the HTTP status is 200 and it passes the `jq` checks; any other response counts as a failure of that source.
- The finished snapshot is built and checked (not empty, valid JSON) in a temporary folder outside `raw/`, then moved into `raw/` with `mv -n` under a lock (`flock`), so an existing file is never overwritten.
- If Steam fails, `steam` is saved as `null` and Twitch is still collected.
- If Twitch fails at any step (login, any page, or a repeated pagination cursor), all Twitch pages from that attempt are discarded and `twitch_stream_pages` is saved as `null`. An incomplete pagination sequence is never kept, because a partial list of streams would give a viewer total that looks valid but is too low.
- If both sources fail, no snapshot is created. The failure is written to the error log (stderr).
- A missing value is never estimated or filled in from nearby collections. It stays missing.
- Exit codes: `0` = complete snapshot saved; `2` = partial snapshot saved; `1` = no snapshot saved (both sources failed, or a file for that minute already exists).

The four manual samples in `raw/` (2026-11-16 to 2026-11-21) were saved before `collect.sh` existed. They contain the full API responses and have no `collection_status` or `source_status` fields; all four are complete.

One manual sample, `raw/2026-11-21/1231.json`, spells the stream ID field `strem_id` instead of `id`. `raw/` is append-only, so the file stays as it is and `bin/normalise.sh` accepts both names.

Example (`raw/2026-11-16/1610.json`): Steam reported 50,401 players; Twitch returned 87 live streams on 2 pages (the second page was empty), with 564 viewers in total.

**Limitations:**

- Steam players and Twitch viewers are different populations. We study how the two series move over time, not causation.
- The Twitch viewer total is a sum over streams fetched in sequential page requests. It is not an atomic snapshot and not a count of unique people. Streams can shift between pages, so duplicate stream IDs must be removed before summing.
- Steam may cache its responses, so the retrieval time is not guaranteed to be the exact measurement time.
- Both values are snapshots every 2 hours. Changes between collections are not observed.
- A partial snapshot contains only one of the two measurements. It can be used for single-source analysis, but not for the paired Steam–Twitch comparison.

## iii. Schema (`data/dataset.csv`)

One row per collection (per raw file). The first line is a header. An empty cell means the value was not measured; it is never `0` and never estimated. The paired Steam–Twitch comparison uses only rows where both `steam_player_count` and `twitch_viewer_count` are present.

| Column | Content | Type / unit |
|---|---|---|
| `collected_at_utc` | Time the collection started | ISO 8601 timestamp, UTC (e.g. `2026-11-16T16:10:32+00:00`) |
| `game_name` | Game the row describes | Text (`Stardew Valley`) |
| `steam_player_count` | Players currently in the game on Steam | Integer, players. Empty if `steam` is `null` (Steam failed or `result` ≠ 1) |
| `twitch_viewer_count` | Sum of `viewer_count` over unique live streams | Integer, viewers (summed per stream). Empty if `twitch_stream_pages` is `null` (Twitch failed) |
| `twitch_stream_count` | Number of unique live streams | Integer, streams. `0` is a valid value (no live streams). Empty if `twitch_stream_pages` is `null` |

Example row, produced from the sample above:

```csv
collected_at_utc,game_name,steam_player_count,twitch_viewer_count,twitch_stream_count
"2026-11-16T16:10:32+00:00","Stardew Valley",50401,564,87
```

## iv. Why these columns

**Included in dataset.csv:**

- `collected_at_utc` is the time axis. Every comparison between the series depends on it.
- `game_name` keeps each row self-describing. It also allows another game or source to be added later without changing the schema.
- `steam_player_count` and `twitch_viewer_count` are the two series the project compares.
- `twitch_stream_count` separates "more viewers per stream" from "more streams". It also makes zero-viewer rows easy to interpret.
- We propose keeping specific per-stream fields `tags` and `language` as they may contain extra information useful for twitch viewer segmentation during analysis, this data may not be reflected in dataset.csv if initial analysis shows no substantial signal (e.g, majority of collections showing streams in English or containing the same tags). We'd rather collect the very lightweight information and have it yield no substantial results than regret not having collected it to begin with.

**excluded from dataset.csv:**
- `retrieval_finished_utc`: a collection takes about 2 seconds, which is negligible against a 2-hour interval.
- `steam_app_id`, `twitch_game_id`, and the whole `twitch_game_lookup` object (`id`, `name`, `box_art_url`, `igdb_id`): constant for a single game. They are documented in section i instead.
- Steam `result`: a status flag used only to validate `player_count`.
- `pagination.cursor`: used only to request the next page.
- `type`, `game_id`, `game_name` per stream: constant (`live`, `490744`, `Stardew Valley`) because the request already filters by game.
- Per-stream fields (`user_id`, `user_login`, `user_name`, `title`, `tag_ids` (always empty),`is_mature`, `thumbnail_url`, `started_at`): they describe individual streamers, not game-level activity, and the research question does not need them. `id` is used only to remove duplicates before counting, where we'll keep only the first occurrence in page order.

*current raw samples were done manually and contain the full data given by the API, future exclusions and inclusions will be projected in collect.sh

The complete responses (containing whichever fields we choose to retain) remain in `raw/`. Because `normalise.sh` rebuilds `dataset.csv` from all of `raw/`, a column can be added later without losing history.

## v. Source field → schema column

| Source field (path in raw JSON) | Schema column | Transformation |
|---|---|---|
| `retrieval_started_utc` (added by our collection) | `collected_at_utc` | Copied unchanged |
| `game_name` (added by our collection) | `game_name` | Copied unchanged |
| `steam.response.player_count` | `steam_player_count` | Copied if `steam` is not `null` and `steam.response.result` = 1, otherwise empty |
| `twitch_stream_pages[].data[].viewer_count` | `twitch_viewer_count` | Sum over all pages, after removing duplicate `id`s. Empty if `twitch_stream_pages` is `null` |
| `twitch_stream_pages[].data[].id` | `twitch_stream_count` | Count of unique `id`s over all pages. Empty if `twitch_stream_pages` is `null` |

## vi. Expected size after one semester

Assumptions: 13 weeks (91 days) × 12 collections per day = **1,092 collections**.

| Target | Measured per collection | Expected after a semester |
|---|---|---|
| `raw/` (uncompressed JSON) | 70,821 bytes (sample with 87 streams) | ≈ 77.3 MB |
| `raw/` (if gzip-compressed) | 11,884 bytes | ≈ 13.0 MB |
| `data/dataset.csv` | 58 bytes per row + 86-byte header | ≈ 63 KB |

Raw file size grows with the number of live streams: each stream adds about 0.8 KB. Even if every collection were twice the size of the sample, `raw/` would be about 155 MB, below the project's 500 MB limit. `dataset.csv` has one row per collection, so its size does not depend on the number of streams.
