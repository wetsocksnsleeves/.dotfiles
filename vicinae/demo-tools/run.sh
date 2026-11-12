#!/bin/bash
# Start a demo_tools module detached from the launcher, so Vicinae doesn't wait on a GUI.
# Usage: run.sh <module> [args...]   Logs go to ~/.local/state/demo-tools/<module>.log
set -euo pipefail

root="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
logs="$HOME/.local/state/demo-tools"
mkdir -p "$logs"
module=$1
shift

uv="$HOME/.local/bin/uv"
[[ -x $uv ]] || uv=$(command -v uv)

nohup "$uv" run --frozen --directory "$root" python -m "demo_tools.$module" "$@" \
  >>"$logs/$module.log" 2>&1 </dev/null &
disown
