#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Record Region (No Clicks)
# @raycast.mode silent
# @raycast.packageName Demo
# @raycast.icon 🎥
# @raycast.description Record a screen region without click ripples. Run again to stop

exec "$(dirname "$(readlink -f "$0")")/record-region.sh" --no-ripples
