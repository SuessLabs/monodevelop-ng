#!/usr/bin/env bash
# Run under xvfb-run with a separate profile for each package.
set -euo pipefail
export HOME
HOME=$(mktemp -d)
export XDG_CACHE_HOME="$HOME/.cache" XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
"$1" --no-redirect >"$HOME/launch.log" 2>&1 &
pid=$!
cleanup() {
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  rm -rf -- "$HOME"
}
trap cleanup EXIT
for ((i=0; i<60; i++)); do
  kill -0 "$pid" 2>/dev/null || break
  if grep -q 'TypeSystemService initialized' "$HOME/launch.log" &&
    xwininfo -root -tree | grep -E '"MonoDevelop".* [0-9]{3,}x[0-9]{3,}'; then
    sleep 2
    if kill -0 "$pid" 2>/dev/null &&
      ! grep -E '^(FATAL|Unhandled|ERROR .*([Uu]nhandled exception|[Cc]omposition can.t load|can.t load extra assembly|Add-in error))' "$HOME/launch.log"; then
      echo "Workbench opened from $1"
      exit 0
    fi
    break
  fi
  sleep 1
done
cat "$HOME/launch.log" >&2
exit 1
