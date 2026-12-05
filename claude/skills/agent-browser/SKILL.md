---
name: agent-browser
description: Use for every browser task, in place of the chrome-devtools MCP or T3 Code's preview tools - QA, checking a page renders, logging in, filling a form, screenshots, reading a web app. Drives a headless browser from the shell with the agent-browser CLI - open pages, read them as an accessibility tree with @eN refs, click, fill, wait, take screenshots, record, and read console and network. Triggers include "open the page", "check it in the browser", "take a screenshot", "click through", "log in", "test the UI", "what does the page show".
allowed-tools: Bash(agent-browser:*)
---

# agent-browser

Before the first agent-browser command in a conversation, run `agent-browser skills get core` and follow it. It prints the usage guide for the installed version. Load its references with `--ref` only when the task needs one.

## Local setup

These rules add to the core guide.

- **Headless only.** Never pass `--headed` unless the user asks for a window. A window moves the user's AeroSpace workspaces around. If the user wants to watch, run `agent-browser dashboard start` and give them `http://localhost:4848`.
- **One session per worktree.** Get the name once with `S=$(agent-browser session id --scope worktree --prefix qa)`. Pass `--session "$S"` on every command, because each Bash call is a new shell. Every skill uses the `qa` prefix, so a login from `local-login` carries over to `visual-qa`.
- **Keep logins.** Pass `--restore` on the first `open`. The session then saves cookies and reloads them on the next run. Local Tanda logins need an emailed 2FA code, so a restored login saves that step.
- **No extensions.** agent-browser drops `--headless=new` whenever an extension is loaded, so any extension opens a visible Chrome window. Never pass `--extension` or add `extensions` to `~/.agent-browser/config.json`. Never pass `--state`; use `--restore` for persistence.
- **Google blocks automation.** Google Search answers agent-browser with a reCAPTCHA page. Never try to solve it. Use DuckDuckGo or Bing for web or image search, or `agent-browser read <url>` for plain pages.
- **Screenshots go to files.** Run `agent-browser --session "$S" screenshot --full <path>` with a path the task needs, then open it with Read to see it. Read pages with `snapshot -i`. Take a screenshot only when the task needs an image, or the content is not in the accessibility tree (canvas, charts, layout).
- **Local URLs.** `https://<name>.test` puma-dev certificates are trusted, so `--ignore-https-errors` is not needed. Log in with the `local-login` skill.
- **Close when done.** Run `agent-browser --session "$S" close`. Closing also saves the restore state.
