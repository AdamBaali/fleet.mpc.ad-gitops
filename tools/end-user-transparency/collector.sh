#!/bin/sh
# Runs as root. fleetd's schedule and result logs are root-only, so this
# loop copies them into a folder the signed-in user owns. The rest of the
# app (and the Claude call) then runs as the user, not as root.
# Usage: collector.sh <out_dir> <owner_user> <parent_pid>
OUT="$1"
OWNER="$2"
PARENT="$3"
LOG_DIR=/opt/orbit/osquery_log
SOCKET=/opt/orbit/orbit-osquery.em

OSQ=$(ls -d /opt/orbit/bin/osqueryd/macos-app/*/osquery.app/Contents/MacOS/osqueryd 2>/dev/null | head -n 1)
mkdir -p "$OUT"

# Stop when the app quits, so no root process outlives it.
while kill -0 "$PARENT" 2>/dev/null; do
  if [ -n "$OSQ" ] && [ -S "$SOCKET" ]; then
    "$OSQ" -S --connect "$SOCKET" --json \
      "SELECT name, query, interval, executions, last_executed, denylisted, output_size, wall_time_ms, user_time, system_time, average_memory FROM osquery_schedule" \
      > "$OUT/schedule.json.tmp" 2>/dev/null && mv "$OUT/schedule.json.tmp" "$OUT/schedule.json"
  fi
  for f in osqueryd.snapshots.log osqueryd.results.log; do
    [ -f "$LOG_DIR/$f" ] && cp "$LOG_DIR/$f" "$OUT/$f.tmp" && mv "$OUT/$f.tmp" "$OUT/$f"
  done
  date +%s > "$OUT/collected_at"
  chown -R "$OWNER" "$OUT"
  chmod -R go-rwx "$OUT"
  sleep 30
done
