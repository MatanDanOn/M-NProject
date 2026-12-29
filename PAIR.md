# PAIR.md — Division of work

**Pair:** Matan Dan On, Nitzan Gavish

Each week lists what each of us did, based on the commits in this repository. This file is updated every week.

## Week 2: create the project, propose data sources (HW1)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Created the repository and `README.md` (2026-11-03). Wrote the source proposals in `SOURCE.md`: Steam vs. Twitch, and supermarket protein promotions (2026-11-06). Registered a Twitch developer application, tested authenticated requests and measured sample sizes (2026-11-06). Added both names to `README.md` (2026-11-06, 2026-11-08). | No commits this week. |

## Week 3: source approval, first raw data, schema (HW3)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Saved the all four manual samples into the raw directory (Steam + Twitch, *Stardew Valley*), made a light edit to SOURCE.md regarding data fields collected during the manual sampling, which may not be needed during automatic sampling | Wrote `SOURCE.md` for HW3 question 9(c): source table, collected content, `dataset.csv` schema, column rationale, field mapping and expected size (2026-11-18). Added `PAIR.md`. Opened issues for open items: missing samples, file-name time zone, Twitch storage terms. |
| AI tools | Used Codex to write manual collection python script | Claude (AI assistant) was used to draft the wording of `SOURCE.md` and `PAIR.md`, check the schema with `jq` and calculate the size estimate. |

## Week 5: automatic collection with `bin/collect.sh` (HW4)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Wrote `bin/collect.sh` in Bash (`curl`, `jq`, redirection) based on our Python reference scripts: fetches Steam once, follows every Twitch page cursor, keeps `id`, `viewer_count`, `language` and `tags` per stream, and publishes one complete UTC snapshot to `raw/YYYY-mm-dd/HHMM.json` without overwriting. Fixed the credentials path for his VM and verified a live collection (2026-11-25). | Reviewed `collect.sh` against the project contract and changed it to keep partial snapshots: each source is collected independently, a failed source is saved as `null`, an incomplete Twitch pagination is discarded, and each snapshot records `collection_status` and `source_status` (exit codes 0/2/1). Added `curl` retries, accepted `tags: null`, moved the credentials default outside the repository, made the script executable in git, added `.gitignore`, and documented all of this in `SOURCE.md` (2026-11-28). |
| AI tools | ChatGPT reviewed and helped revise the Bash collector, and tested pagination and failure handling against saved responses. | Claude (AI assistant) reviewed the collector against the contract, wrote the changes and tested them against mocked responses in a temporary copy. A second AI assistant reviewed the partial-snapshot design. |

## Week 6: move to the course server and run `collect.sh` with `cron` (HW5)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Worked on this step together with Nitzan in a joint session on Nitzan's VM: went over the server move and the `cron` schedule, and reviewed the `jq` fix and the new `README.md` entries (2026-12-01). | In the same joint session, ran the commands from his VM: set up SSH key login to the course server, copied the project with `rsync`, ran `bin/collect.sh` there by hand, added the `cron` line with `EDITOR=nano crontab -e` and checked the scheduled run. Diagnosed the crash on the server (`jq` 1.6 does not accept `$end`), fixed it in `collect.sh` and documented both server problems in `README.md` (2026-12-01). |
| AI tools | None this week. | Claude (AI assistant) ran the commands in the VM terminal under Nitzan's supervision, helped diagnose the `jq` version error, tested the Twitch `jq` filters on the server's `jq` 1.6 and drafted the `README.md` and `PAIR.md` text. Nitzan typed the server password himself. |

## Week 7: make the collector more reliable (HW6)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Reviewed the HW6 collector against the assignment and verified that the existing scheduled runs had recorded five partial snapshots. Removed a redundant `ln` that could save a snapshot and then report failure. Updated the final `mv` to preserve existing snapshots and added `flock` so concurrent runs cannot overwrite a reading from the same minute (2026-12-11). | Prepared the initial HW6 revision of `bin/collect.sh` from the assignment requirements and gave it to Matan, who committed it: moved the existing retries, delay and timeout into a shared `fetch` function (the timeout is now written as `--max-time 30`), added a project User-Agent to every `curl` call, required HTTP 200, saved each response to a file outside `raw/` before checking it with `jq`, and checked the assembled snapshot before moving it into `raw/` with `mv` instead of `ln`. Kept the existing partial-snapshot behavior (prepared 2026-12-10, committed 2026-12-11). Documented the new request rules (User-Agent, 30-second limit, HTTP 200 only, check before `mv -n`) in `SOURCE.md` (2026-12-12). |
| AI tools | Used Codex to review the HW6 requirements and test the collector locally with simulated API responses, including partial snapshots and concurrent saves. | Claude (AI assistant) checked the existing collector against the HW6 requirements, wrote the revision and tested it in a temporary copy against simulated API responses: a normal run, HTTP 204 and 404 from Steam, a failed Twitch login, both sources failing, and an existing snapshot file (2026-12-10). It ran the same tests again on the merged version with `flock` and drafted the `SOURCE.md` update (2026-12-12). |

## Week 8: build the dataset and find missing collections (HW7)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Reviewed both scripts against HW7 and checked the server samples for partial collections (2026-12-18). Merged PR #10 and corrected the first scheduled run in `bin/gaps.sh` to 2026-12-02 20:00 UTC. Split the `jq` logic in `bin/normalise.sh` into separate Steam and Twitch functions, added `jq -e` to catch empty input and an `ERR` trap to remove an incomplete CSV if processing fails (2026-12-20). | Added `bin/normalise.sh`, which rebuilds `data/dataset.csv` from all of `raw/`, and `bin/gaps.sh`, which lists scheduled collections that have no file. Documented the `strem_id` sample and the schedule start in `SOURCE.md`. |
| AI tools | Used Codex to review both scripts, refactor the `jq` filter, test missing and partial collections locally, compare CSV output before and after the changes, and write this entry. | Claude (AI assistant) wrote a reference version of both scripts, tested them in a temporary copy of the repository and drafted the `SOURCE.md` and `PAIR.md` text. |

## Week 9: analyse Steam and Twitch activity (HW8)

| | Matan Dan On | Nitzan Gavish |
|---|---|---|
| Work | Requested a review of PR #11 against HW8 and the project contract. Chose to keep Nitzan's original commit and requested separate changes for undefined correlations, safe output, peak selection, early samples, stream metrics and sample counts. | Added the first version of `bin/analyse.sh` in PR #11 and tested it on the four repository samples. |
| AI tools | Codex reviewed the code, reproduced edge cases, implemented the follow-up commits, wrote tests and documentation, and ran local checks on synthetic inputs and five local manual samples. Codex also verified the analysis on the course server and documented the missing readings in [issue #13](https://github.com/MatanDanOn/M-NProject/issues/13). | Claude assisted with writing and testing the original script, as recorded in PR #11. |

### Week 9 review and verification

Matan chose to build on [Nitzan's PR #11](https://github.com/MatanDanOn/M-NProject/pull/11) before merging to main. At Matan's request, Codex created `matan/hw8-analysis` from Nitzan's commit, split the changes into six implementation commits, added [repeatable tests](tests/analyse.sh), updated the README and opened [PR #12](https://github.com/MatanDanOn/M-NProject/pull/12). The separate commits make each decision easier to review.

Local checks with jq 1.7.1 covered incomplete rows, real zeros, undefined correlations, rounding near a peak and preservation of previous findings after a failure. Codex cross-checked both Pearson coefficients and all 12 hourly group sizes on 1,092 synthetic rows. All five local manual samples preceded the cutoff. These checks do not establish a result for the research question.

### Course-server verification (2026-12-30)

Matan connected the VM to the course server and requested a check against the full dataset. Codex ran `tests/analyse.sh`, `bin/normalise.sh` and `bin/analyse.sh` in a temporary checkout of `3316600` with jq 1.6. The tests passed. An independent Python calculation from the CSV confirmed the sample counts, both correlations, all three averages and both peak hours after rounding.

Through 2026-12-29 22:00 UTC, 253 of 332 rows were complete pairs within the scheduled period. Six rows preceded the cutoff. The raw files confirmed 72 Twitch failures from December 20 to 26 and one separate Steam failure. At Matan's request, Codex opened [issue #13](https://github.com/MatanDanOn/M-NProject/issues/13) to preserve this history for the final report and updated [PR #12](https://github.com/MatanDanOn/M-NProject/pull/12) with the results. The missing readings may affect the preliminary correlations of −0.19 for players vs. viewers and −0.41 for players vs. streams.

### Initial prompt to Codex (representative English paraphrase)

> Review Nitzan's analysis script against HW8, our project contract and the CSV produced by normalise.sh. Explain the issues so we can agree on the changes. Then implement the agreed plan on a separate branch based on his commit, preserving his work. Handle undefined correlations, protect previous findings, select peaks before rounding, exclude early manual samples, analyse active streams and report sample coverage. Use small, clearly explained commits, test the changes, document our work and AI assistance, and open a pull request to main for review.

This paraphrase combines Matan's initial review request and subsequent implementation instructions. The purpose of using Codex was to check edge cases and implement the agreed changes under the submission deadline while keeping each step easy to study in Git.
