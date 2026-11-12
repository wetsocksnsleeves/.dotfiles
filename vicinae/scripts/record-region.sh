#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Record Region
# @raycast.mode silent
# @raycast.packageName Demo
# @raycast.icon 🎥
# @raycast.description Record a screen region with click ripples to ~/Documents/Videos. Run again to stop

pid_file="$HOME/.local/state/demo-tools/record.pid"
if [[ -f $pid_file ]]; then
  pid=$(<"$pid_file")
  if ps -p "$pid" -o command= 2>/dev/null | grep -q 'demo_tools\.record'; then
    kill -TERM "$pid"
    echo "Recording stopped"
    exit 0
  fi
fi

tools="$(dirname "$(readlink -f "$0")")/../demo-tools"
"$tools/run.sh" record "$@"
