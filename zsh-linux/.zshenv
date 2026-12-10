# Read by every zsh, including non-interactive ones (scripts, editors, agents,
# MCP servers). `mise activate` in .zshrc only updates PATH from a prompt hook,
# so non-interactive shells never see mise tools without the shims here.
export PATH="$HOME/.local/share/mise/shims:$PATH"
