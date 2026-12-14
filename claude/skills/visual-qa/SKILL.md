---
name: visual-qa
description: Run any browser QA of a branch and hand back a self-contained HTML report with the screenshots. Two modes. Checklist mode works through a PR's QA items (or steps the user lists), records pass/fail for each with screenshots, and needs no visual change. Compare mode captures before/after screenshots (or GIFs) of a UI change on the branch and on master. Use whenever the user asks to "qa", "do the qa items", "complete the qa items", "browser qa", "test it in the browser", "check it works in the browser", "visual qa", "qa the visuals", "check how this looks", "screenshot before and after", "show me the before and after", "did this change render correctly", "record a gif of this flow", or runs /visual-qa. Not for benchmarks or test-suite runs with no browser step.
---

# Visual QA

Prove a branch's behaviour in the browser with evidence, and hand back one HTML report. Every QA run ends with that report, including runs where every item passes and runs that only partly finished. A chat summary on its own is not a finished QA.

## Pick the mode

- **Checklist mode.** The user asks to do the QA items, test something in the browser, or check that a change works. The change may be a permission, a perf fix or anything else with no visual difference. Skip Phase 0 and Phase 4 and follow "Checklist mode" below.
- **Compare mode.** The user asks how a change looks, or for before/after. Run Phases 0 to 6.

If the request is ambiguous, use checklist mode. It needs no branch swap.

## Where to QA

There are two kinds of site: the remote dev site and a local puma-dev site. The checkout the session runs in decides which one to use. Set the site up yourself. Hand a step back to the user only where a section below says to.

First, be on the branch under test. For a PR, check out the PR's own branch in this checkout. If another worktree holds that branch, park that worktree on a new `chore/park-<dir>-worktree` branch, never a detached HEAD. Don't build a side QA branch from an older commit to avoid migrations.

Then run the puma-dev check from `~/.local/share/agent-logins/puma-dev.md`.

| Check result | Site | Setup |
|---|---|---|
| `puma-dev: https://<name>.test` | local puma-dev, served from this worktree | "Local puma-dev site" below, from step 5 |
| Fails, and the session is in the main checkout `~/dev/payaus` | remote dev site, `https://etaotsai.dev.apac.adnat.co` | "Remote dev site" below |
| Fails in any other worktree | local puma-dev, after you set it up | "Local puma-dev site" below, from step 1 |

Never guess a URL that isn't in this table. Ask the user instead.

### Local puma-dev site

Runs Rails natively on the Mac. It shares the local `payaus_development` database with every other puma-dev worktree. Details are in `bin/native/AGENTS.md`.

1. `bin/native/dev setup </dev/null`. It writes `.native.env` and `.pumaenv` and links `~/.puma-dev/<dir>`. It needs no sudo while the machine-wide services are up (check with `bin/native/dev status`). Ask the user to run it only if it stops at a sudo prompt.
2. In `.native.env`, change `ACTIVE_STORAGE_AWS_BUCKET` and `AWS_BUCKET` from `payaus-development` to `<dir>-development`. Setup leaves both wrong.
3. Install what is missing: `bundle install`, and `corepack yarn@<packageManager version> install --immutable` if there is no `node_modules`.
4. Run pending migrations against the shared local database without asking: `set -a; source .native.env; set +a; mise exec ruby@$(cat .ruby-version) -- bin/rails db:migrate`. A data migration can queue once-off jobs that this worktree's worker then runs. Name any you saw in the final reply.
5. `bin/native/dev start` in the background, with a timeout of about 15 minutes. It starts the worker and `webpack watch` and prints `Ready at https://<dir>.test` once Rails answers and webpack has built. When JS changes after that, wait for webpack before testing again.
6. Log in with the `local-login` skill. The login sends a code by email, so the worker must be running. If the page asks for an authenticator app, click "email me a verification code".
7. When done, leave the site running and say so. `bin/native/dev stop` stops only this worktree.

Local seed orgs and records may not match another environment's. A record a teammate or bot names may not exist here. Check the database before you reproduce their steps.

### Remote dev site

The dev box serves `https://etaotsai.dev.apac.adnat.co` from whichever worktree `bin/tunnel` syncs, normally `~/dev/payaus`. Its database is shared by every developer and holds scrubbed production data. Details are in `bin/AGENTS.md`.

1. Run `DISABLE_DEV_NOTIFICATIONS=true bin/dev status`. It shows which worktree and branch the box syncs, and whether Rails, webpack and the worker run.
2. If the box syncs a different branch from the one under test, ask the user before switching it. That changes what their dev box serves. Use the swap in Phase 1.
3. If the tunnel or a service is down, ask the user to run `bin/run <worktree name>`, or the command `bin/dev status` prints. Starting the box needs their terminal.
4. Check `bin/dev migrate_status`. Ask the user before running `bin/dev migrate`, because the database is shared.
5. `DISABLE_DEV_NOTIFICATIONS=true bin/dev wait` in the background. It prints `Ready at <url>` once the box has synced, Rails answers and webpack has built.
6. Log in as the user's dev-site account. If you hit a login wall, ask the user to log in in the browser panel. The `local-login` credentials only work on puma-dev sites.

Don't move a branch into a puma-dev worktree to dodge a down dev box. Ask the user.

## Which browser

Use wulf-browser, following the `wulf-browser` skill. Open one session for the whole run in the workspace's side panel, with its own profile and a 1440 px layout width, and keep its id:

```bash
B=$(wulf-browser open <url> --split right --profile qa --viewport clip:1440 | sed -n 's/^opened //p')
```

The `qa` profile keeps its login between runs and never touches the user's own profile. The user can watch the panel, and every command still works while the panel is hidden. Don't use the chrome-devtools MCP or T3's `preview_*` tools.

Command reference for this skill (each one runs as `wulf-browser action --browser "$B" -- ...`):

| Step | Command |
|---|---|
| Go to a page | `open <url>` (navigates the active tab) |
| Wait for real content | `wait --text "<text>"` or `wait @eN` |
| Read the page | `snapshot -i` |
| Act | `click @eN`, `fill @eN "<text>"`, `select @eN "<value>"`, `press Enter` |
| Screenshot | `screenshot --full <run_dir>/<name>.png`, or `screenshot <run_dir>/<name>.png` for the viewport only |
| JavaScript | `eval "<expression>"`, or `eval --stdin` for a multi-line script |
| Console and network | `console`, `errors`, `network requests` |
| Video | `record start <run_dir>/<name>.webm` / `record stop` |

The layout width comes from `--viewport` on `wulf-browser open` (`clip`, `clip:<width>`, `fit`, `fit:<width>` or `native`; check `wulf-browser open --help` if one is refused). Don't change it with `set viewport`. Keep `clip:1440` for screenshots, full-page ones included: `fit:1440` scales the page down to the panel, so its screenshots come out narrower than 1440 px and change with the panel's width. `--init-script` has no effect on a browser that is already open, so to time requests read `performance.getEntriesByType("resource")` from the page after it loads.

## Screenshots

Always pass a path into the run directory to `screenshot`. Open the saved file with Read to check what it shows before it goes in the report.

Run directory: `tmp/visual-qa/<timestamp>/` inside the repo (gitignored). Fall back to the session scratchpad if `tmp/` is not ignored.

## Phase 0 — Gate: is this change even visual?

```bash
bash scripts/detect_visual_changes.sh master
```

Act on the verdict:

- **not visual** — say so, name the changed files, and offer checklist mode instead. Do not build a before/after report of identical screens.
- **possibly visual** — read the MAYBE files. A helper that returns markup or a controller that swaps a template or flash is visual; one that changes an ivar consumed by an unchanged partial usually is not. Decide, state the reasoning in one line, then continue or stop.
- **visual** — continue.

Then check for `db/migrate/` in the diff. If migrations are present, the baseline pass will run master's code against a migrated database. Tell the user, and offer to skip the baseline (after-only report) rather than capture a broken BEFORE.

## Phase 1 — Resolve the serving checkout

The URL is served by exactly one working copy. Switching *that* copy's branch is what produces the before/after pair. Working in a worktree and flipping the worktree's own branch changes nothing if a different directory backs the URL.

| URL | Serving checkout | Restart |
|---|---|---|
| `https://<user>.dev.<region>.adnat.co` | `~/dev/payaus` | handled by the dev box; poll |
| `https://<name>.test` (puma-dev) | the directory symlinked at `~/.puma-dev/<name>` | `touch <dir>/tmp/restart.txt` |
| `http://localhost:3000` | ask the user which directory it was booted from | ask |

Confirm the resolved directory with the user before touching any branch.

If the current worktree passed the puma-dev check, it is the serving checkout. Flip its own branch and skip the swap below.

If the serving checkout is a different directory (the dev box serves `~/dev/payaus`), a branch can't be checked out in both places at once. Park the current worktree on a new branch with `git switch -c qa-park-$(basename "$PWD")`, never a detached HEAD. Then check the feature branch out in the serving checkout. Phase 5 reverses both steps.

Record, before changing anything:

```bash
SERVING_DIR=<resolved>
FEATURE_BRANCH=$(git -C "$SERVING_DIR" branch --show-current)
ORIGINAL_BRANCH=$FEATURE_BRANCH
```

## Phase 2 — Agree the shot list

Propose the screens and get confirmation before capturing. For each: a label, a path, and what the user should be looking at. Derive candidates from the changed view files, not from imagination.

Mark each shot **still** or **GIF**:

- **still** — layout, spacing, colour, copy, a row appearing or disappearing.
- **GIF** — the change is only visible in motion: modal open/close, dropdown, hover state, drag, multi-step form, a Turbo Stream update landing.

Default to stills. A GIF costs 3–6 captures and a lot more report weight.

## Phase 3 — Capture AFTER (feature branch)

The serving checkout is already on the feature branch, so capture this side first.

Use the wulf-browser commands from "Which browser":

1. Use the same session, opened with `--viewport clip:1440`, for every capture in both passes. A different viewport makes the pair uncomparable.
2. `open` the URL, then `wait` for real page content — not a fixed sleep.
3. Confirm you are not looking at a login redirect. If you are, log in with `local-login` (or ask the user, if the puma-dev check fails); do not screenshot a login page and call it a baseline.
4. `screenshot --full <run_dir>/<slug>-after.png`, or leave out `--full` when the user wants only the visible area.

Name files `<slug>-after.png`. For a GIF, capture ordered frames with `screenshot` into `<slug>-after-frames/frame-01.png`, `frame-02.png`, … then:

```bash
bash scripts/make_gif.sh <frames_dir> <out.gif> 1.2 900
```

Keep captures deterministic: same window size, same logged-in user, same seed record. If a page shows a live clock or "2 minutes ago", note it so the report reader does not read it as a regression.

## Phase 4 — Capture BEFORE (base branch)

```bash
git -C "$SERVING_DIR" checkout master
bash scripts/wait_for_app.sh "<base_url>" 180
```

If the change touched SCSS/JS and the environment compiles assets, the bundle must rebuild before the baseline is meaningful — wait for the watcher, or say the baseline is unverified.

Repeat Phase 3 exactly: same viewport, same URLs, same order. Name files `<slug>-before.png`.

A 404 or missing element on master is a legitimate result — the screen is new. Record it as a null `before` with `before_missing_text`, do not fake a baseline.

## Phase 5 — Restore (mandatory)

Restore even if capture failed midway. Never leave the user's checkouts moved.

```bash
git -C "$SERVING_DIR" checkout "$ORIGINAL_BRANCH"
bash scripts/wait_for_app.sh "<base_url>" 180
git -C "$SERVING_DIR" branch --show-current
```

If Phase 1 parked the current worktree, put the serving checkout back on `master`, switch the worktree back to the feature branch, and delete the `qa-park-*` branch.

## Phase 6 — Build the report

Write `manifest.json` in the run directory, then:

```bash
ruby scripts/build_report.rb <run_dir>/manifest.json
open <run_dir>/report.html
```

Manifest schema — image paths absolute, `before` may be `null`:

```json
{
  "title": "Wage comparison profiles list",
  "branch": "bug/eng-5107",
  "base": "master",
  "url_base": "https://etaotsai.dev.apac.adnat.co",
  "summary": "One plain sentence on what changed for the user.",
  "shots": [
    {
      "label": "Profiles index",
      "url": "/users/1/wage_comparisons",
      "note": "Current profile row no longer duplicated.",
      "before": "/abs/path/index-before.png",
      "after": "/abs/path/index-after.png"
    },
    {
      "label": "Compare modal",
      "url": "/users/1/wage_comparisons",
      "note": "Interaction recorded.",
      "before": null,
      "after": "/abs/path/modal-after.gif",
      "before_missing_text": "Modal did not exist on master"
    }
  ],
  "notes": ["1440 px layout width", "Logged in as sysadmin", "No console errors on either branch"]
}
```

The builder embeds every image as a data URI, so the report is a single portable file. Images are click-to-zoom. Each image has a Download button. Stills also get a Copy image button that puts a PNG on the clipboard for pasting into a PR. Browsers can't put an animated GIF on the clipboard, so GIFs get a Copy path button and a hint to attach the file through the PR's file picker.

Keep it minimal — the report is evidence, not a writeup. `summary` is one sentence. `note` is one line per screen, describing what to look at. `notes` records the capture conditions so the reader can trust the pair.

Finally, report to the user in chat: the report path, and anything the screenshots did **not** cover.

## Checklist mode

Use this mode for a PR's QA items or any browser check that has no before/after. It needs no visual-change gate and no master baseline, so the branch never moves.

1. **List the items.** Take them from the PR body's QA checkboxes (`gh pr view --json body`) or from the user's message. Number them and confirm the list in one short message unless the user already named the items.
2. **Set up.** Do the "Where to QA" and "Which browser" checks, and log in with `local-login`. Create the run directory.
3. **Run each item.** Do the steps in the browser. For each item, save at least one screenshot that shows the result (saved into the run directory as described under "Screenshots", named `<NN>-<slug>-<step>.png`). Take one per meaningful step when the result spans several screens, for example a picker opened and then a search result. When the evidence is not on screen (a network response, a console error, a count), say so in the item's `note`, and screenshot the closest visible state.
4. **Record a status per item.** Use `pass`, `fail` or `blocked`. `blocked` means the item could not be run, for example a missing seed record or a login wall. Do not mark an item pass without a screenshot or a stated check behind it.
5. **Clean up** test records you created, and stop any impersonation.
6. **Build the report**, even when some items failed or were blocked:

   ```bash
   ruby scripts/build_report.rb <run_dir>/manifest.json
   open <run_dir>/report.html
   ```

   ```json
   {
     "mode": "checklist",
     "title": "Shift-creatable teams",
     "branch": "perf/rosters-overview-shift-creatable-teams",
     "url_base": "https://slot-2.test",
     "summary": "Both QA items pass.",
     "shots": [
       {
         "label": "1. An organisation admin can create a shift in any team",
         "status": "pass",
         "url": "/rosters_overview",
         "note": "Shift saved in Team Leader (200). The picker lists all six teams.",
         "images": [
           { "caption": "Team picker", "path": "/abs/path/01-admin-picker.png" },
           { "caption": "Saved shift", "path": "/abs/path/01-admin-saved.png" }
         ]
       }
     ],
     "notes": ["1440 px layout width", "Logged in as Etao Admin, org 368532", "JS rebuilt before testing"]
   }
   ```

   Image paths are absolute. `status` must be `pass`, `fail` or `blocked`, and the builder exits with an error on anything else. A shot can use `after` for a single image in place of `images`.

7. **Reply in chat** with the report path on its own line, one line per item with its status, and anything the run did not cover.

## Gotchas

- **One session per run** — always pass `--browser "$B"`, so you never drive another agent's browser. Two runs can share the `qa` profile and its login.
- **`no browser <id>` right after `open`** — the session can take a moment to register. Run the `action` again with the id `open` printed; don't open a second session.
- **Close the session when done** — find its pane with `wulf browser list` and run `wulf browser close <pane_id>`. The `qa` profile keeps the login for next time. Leave it open if the user wants to look at the result.
- **Never `git stash`** — the stash stack is shared across worktrees. Commit or leave changes in place.
- **Uncommitted changes in the serving checkout** block the branch flip. Stop and ask; do not discard them.
- **Full-page screenshots of long pages** produce large PNGs and a heavy report. Capture the relevant region or set a sensible viewport for pages over ~4000px tall.
- **`before` and `after` must differ.** If they are identical, the change is not visible at that URL — say so rather than shipping a report that proves nothing.
