#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Snap Region
# @raycast.mode silent
# @raycast.packageName Demo
# @raycast.icon 📸
# @raycast.description Freeze the screen, select a region, annotate it, then copy or save

tools="$(dirname "$(readlink -f "$0")")/../demo-tools"
"$tools/run.sh" snap
