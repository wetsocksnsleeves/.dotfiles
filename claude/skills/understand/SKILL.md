---
name: understand
description: Use when the user explicitly requests this functionality.
disable-model-invocation: true
---

Take a look at the current branch, it's changes, and the related PR, and PR body.

Also take a look at unstaged changes.

## Linear ticket

Gather context from the Linear ticket behind this work when one exists.

- Find the ticket ID or URL from, in order: the user's message, the PR body and title (look for `linear.app/...` links and IDs like `ENG-1234`), then the branch name (e.g. `fix/eng-5542-...` means `ENG-5542`).
- Fetch the issue with `mcp__linear-server__get_issue`. Read the description, status, priority, labels, assignee, parent issue and project.
- Read the comments with `mcp__linear-server__list_comments`. Repro steps, scope changes and decisions often live there, not in the description.
- Follow links that bear on the goal: a parent issue, related or duplicate issues, attached Linear documents (`mcp__linear-server__get_document`), and screenshots (`mcp__linear-server__extract_images`). Stop at one hop. Don't crawl the whole project.
- Compare the ticket against the branch. Note acceptance criteria the diff doesn't cover yet, and changes in the diff the ticket doesn't ask for. Use this when judging completion.

If no ticket turns up, skip this section without comment. If the Linear MCP tools are missing, fail to authenticate, or return errors, skip this section and carry on with the rest of the command. Don't retry or ask the user to fix it mid-task. Mention it in the final line of the reply instead (see below).

Think about what has changed and why. If the intent or the goals are still unclear after reading everything, ask brief questions one at a time until you understand, then write the summary.

## Summary

The user can already read the PR body, so don't retell it. Explain how the changes achieve the intent and how they connect, so the user knows what each part of the diff is for before reading the code, and which parts need a careful read.

Write the reply in this order:

1. **Size.** One line giving the meaningful lines added and removed and the file count, then what was left out of the count: `Meaningful change: +142 / −37 in 6 files (tests +310, generated +88 left out)`. See "Counting the size" below.
2. **Intent.** Two or three sentences on the problem or goal and the approach this branch takes. Name the mechanism ("builds one Schedule per team and reuses it"), not only the benefit ("improves performance").
3. **Steps.** One numbered section per step of the solution, in the order the code runs: request to controller to model to view, or user action to reducer to selector to component. The heading is one line saying what the step does. Under it, one bullet per file that serves the step: a tag, `path:line`, the method or component name, then one or two sentences on what changed and why the step needs it. Files that serve a step in the same way share a bullet. See "Themes" and "Tags" below.
4. **How it ties together.** One to three sentences on how the steps depend on each other. Say which step does the work, which steps make it safe, and anything non-obvious (a cache, an ordering constraint, a guard) that would break the change if someone removed it.
5. **Read closely.** The one to three hunks most likely to hide a bug, each as `path:line` and one sentence on what could go wrong there. Pick them from the `[review]` bullets. Changed conditions, ordering, caching, nil handling, permission checks, concurrency and migrations are the usual candidates. If every change is `[mechanical]`, write "Nothing stands out."
6. **Tests.** One or two sentences on the behaviours the new or changed tests cover, and any `[review]` change that no test covers. Don't list the test files.
7. **Other files.** One line each for changed files that don't belong to a step, such as locales, types, constants and config.
8. **Completion.** One or two sentences on how complete the work is. Include ticket criteria the diff doesn't cover yet and changes the ticket didn't ask for.

### Themes

When the branch serves one concern, use numbered steps as above. When it mixes concerns, such as a feature plus a refactor it needed plus an unrelated cleanup, group by theme first. Give each concern a heading, two to five in all, with the theme that carries the intent first. Number the steps inside each theme in the order the code runs, and say in "How it ties together" how the themes depend on each other. Don't split a single concern into themes just to make the reply look organised.

When the branch is a single call path, such as a perf fix or one data flow, draw it as an indented tree instead of numbered steps. Put `path:line` at each hop and mark the hops the branch adds or changes with `[new]` or `[changed]`, followed by a tag. Keep "How it ties together" after the tree.

### Tags

Start every file bullet, and every changed hop in a tree, with one tag:

- `[review]`: the change alters behaviour. New or changed logic, conditions, queries, data shape, side effects or error handling.
- `[mechanical]`: behaviour stays the same. Renames, moves, extracting a method without changing what it does, passing a new argument through, and wiring that registers or exports something.

If you aren't sure, use `[review]`.

### Counting the size

Count from the merge base to the working tree, so staged and unstaged changes are included: `git diff --numstat $(git merge-base master HEAD)`. Add untracked files from `git ls-files --others --exclude-standard`, counting all their lines as additions. Skip binary files (numstat shows them as `-`).

Leave these out of the meaningful count and report them in the brackets, naming only the groups that are non-zero:

- **tests**: the test files defined below.
- **generated**: Sorbet RBI files (`*.rbi`), lockfiles (`Gemfile.lock`, `yarn.lock`, `package-lock.json`, `pnpm-lock.yaml`), `db/schema.rb`, `db/structure.sql` and snapshot files under `__snapshots__/`.

### Files

Every changed file that isn't a test or generated file appears exactly once, under a step or under Other files:

- Include files changed on the branch (`git diff master...HEAD --name-only`) and files with staged, unstaged or untracked changes (`git status --short`).
- Test files are anything under `test/` or `spec/`, or ending in `_test.rb`, `.test.js` or `.test.tsx`. Cover them in the Tests section only. Generated files appear only in the Size line.
- Describe the change, not the whole file.

If you skipped the Linear ticket because the MCP was unavailable, end the reply with one line saying so and naming the ticket ID you couldn't read.

### Example

This example shows the shape only. The files and numbers are made up.

```
Meaningful change: +64 / −21 in 4 files (tests +118, generated +12 left out)

The overview builds a new Schedule for every schedule card while it
serialises, and that's most of the 1.8 s. This branch builds one
Schedule per team and reuses it for every card in that team.

1. Build one Schedule per team
   - [review] rosters_overview_controller.rb:212
     `shift_creatable_team_ids` builds the Schedule before the loop
     and passes it down, so the loop no longer calls Schedule.new.
   - [mechanical] schedule_card_serializer.rb:30 takes the Schedule
     as a new keyword argument and passes it to `cost_for`.

2. Reset it between cards
   - [review] schedule.rb:88 the new `reassign!` overwrites the fields
     that differ per card, so values from the previous card don't leak.

3. Keep permission checks correct
   - [review] ability.rb:40 `can?` caches by object, so one shared
     Schedule would return the first card's answer for every card.
     The fix clones per team, not per card.

How it ties together: step 1 removes the cost, step 2 makes the
reuse safe, and step 3 stops the reuse from breaking permissions.

Read closely
- schedule.rb:88 a field added to Schedule later and missed by
  `reassign!` would carry over from the previous card.
- ability.rb:40 the clone has to happen before the first `can?` call
  for that team, or the cache already holds the wrong answer.

Tests: cover one team with several cards and two teams with different
permissions. Nothing tests a card whose team has no schedule.

Other files
- config/locales/en.yml: two new error strings.

Completion: done apart from the ticket's request for a benchmark
on org <org-id>, which the PR body doesn't have yet.
```

A branch with several concerns uses theme headings above the steps:

```
A. Bulk-archive shifts (the intent)
   1. Select several shifts ...
   2. Archive them in one request ...

B. Extract ShiftSelection from the overview reducer (needed by A)
   1. ...

C. Unrelated: fix a typo in the export filename
   - [mechanical] ...
```
