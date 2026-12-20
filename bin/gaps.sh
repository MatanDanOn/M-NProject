#!/bin/bash
# Prints the date and time (UTC) of every scheduled collection that has no file in raw/.
# No arguments. Run from the repository root.
set -e

first='2026-12-01 14:00'   # first scheduled cron run (UTC)
interval=7200              # cron: 0 */2 * * * = every 2 hours, in seconds

slot=$(date -u -d "$first" +%s)
last=$(date -u -d '10 minutes ago' +%s)   # a run that has just started may not be saved yet

while [ "$slot" -le "$last" ]
do
    file="raw/$(date -u -d "@$slot" +%Y-%m-%d/%H%M).json"
    if [ ! -e "$file" ]; then
        date -u -d "@$slot" '+%Y-%m-%d %H:%M UTC'
    fi
    slot=$((slot + interval))
done
