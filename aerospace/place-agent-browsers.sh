#!/bin/bash
# Run by the on-window-detected rule in .aerospace.toml after it moves a new
# Chrome for Testing window (the chrome-devtools MCP browser) to workspace F.
# Keeps at most PER_WORKSPACE of those windows in F and moves the newest extra ones to G.

BUNDLE_ID=com.google.chrome.for.testing
PER_WORKSPACE=${AGENT_BROWSERS_PER_WORKSPACE:-4}

sleep 0.2

aerospace list-windows --workspace F --app-bundle-id "$BUNDLE_ID" --format '%{window-id}' |
  sort -n |
  tail -n +"$((PER_WORKSPACE + 1))" |
  while read -r window_id; do
    aerospace move-node-to-workspace --window-id "$window_id" G
  done
