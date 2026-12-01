---
name: create-pr
description: Create a GitHub pull request for the current branch with gh, with a conventional-commit title and a short PROBLEM / CAUSE / SOLUTION body, plus a QA section only when there are QA items to list. Use when the user asks to create, open, raise, make or spin up a PR or pull request, push the branch up as a PR, or write, rewrite or update the body of a new or existing PR, including when a later change means the body no longer matches the diff.
user-invocable: false
---

# Create PR

Open a pull request with `gh pr create`, using the title format and body template below. The same template applies when updating an existing PR's body. It takes precedence over any PR body prose style in the repo's AGENTS.md or CLAUDE.md.

## Which thread

"Spin up a PR" with no thread named means the current thread. Do the work in this checkout (`git rev-parse --show-toplevel`) and follow the steps below.

If the user names a thread, or asks for another or a new thread, use the herdr-management skill ("Spinning up a PR in another thread") instead. A named thread does the work in its own checkout. An unnamed "another thread" reuses a free slot thread if there is one. Only a new thread, or an unnamed one with no free slot, gets a new slot-N worktree. Don't create a worktree from this session, and don't `cd` into one, use `EnterWorktree`, or start a subagent with `isolation: "worktree"`. The user only works in checkouts they can reach by navigating herdr.

## Steps

1. Check the branch. If it is `master` or `main`, create a new branch in this checkout with `git switch -c <branch>`, which carries uncommitted changes over. Name it with the branch rules in the user's CLAUDE.md: a type, a slash, the Linear ticket id in lowercase if there is one, then lowercase words joined by hyphens. If the branch is already a feature branch for this work, use it.
2. Run `git status`. If there are uncommitted changes, ask whether to commit them before you continue. Never commit without asking.
3. Work out what the branch does from `git log master..HEAD` and `git diff master...HEAD`. If the branch name or a commit names a Linear ticket (for example `ENG-1234`), read the ticket for the problem it describes.
4. Push the branch with `git push -u origin HEAD`.
5. Write the body into a file in the session scratchpad. Passing it with `--body-file` keeps backticks and markdown away from the shell.
6. Run `gh pr create --title "<title>" --body-file <file>` with a `--label` flag for each label from the Labels section below. If the repo's AGENTS.md or CLAUDE.md sets more PR rules, such as draft status, assignee or labels, add those flags.
7. Reply with the PR URL.

## Updating an existing PR

When the PR already exists, skip creating the branch and the PR. Work out what the branch does now with step 3, then write the whole body again from the matching template (default or shape work), even if the old body used a different format. Run `gh pr edit <number> --body-file <file>`, and add any missing labels from the Labels section with `--add-label`. Push any unpushed commits, but ask before committing anything that isn't committed yet. When prompting another thread to update its PR body, tell it to use this skill's template.

## Title

Start with a conventional commit type: `feat`, `fix`, `chore`, `refactor`, `perf`, `test`, `docs`, `build` or `ci`. Use `spike` for an exploratory PR that tries out an approach and isn't meant to merge as is. When there is a Linear ticket, add it in lowercase after a slash. Then a colon and a short lowercase summary of what changes for the user.

- `feat: allow profile image upload on web view`
- `fix/eng-5716: square split by category not creating streams`
- `spike: stream pos sales over websockets`

## Labels

Add every label that fits the PR:

- `feature` for new behaviour (usually a `feat` title)
- `bug` for a fix to broken behaviour (usually a `fix` title)
- `refactor` for a change to code structure that keeps behaviour the same
- `api-only` when the change only affects the API and nothing in the web or mobile UI
- `not-user-facing` when no user can see the change, such as tooling, CI, tests or internal cleanup
- `security` when the PR fixes or hardens a security issue, such as an IDOR, a permission check or data exposure

Most PRs get one of `feature`, `bug` or `refactor`, plus any of the other three that apply. If none fit, add no label. If you can't tell whether one applies, ask the user before you create the PR.

## Body

Keep it short. A reviewer should be able to read the whole body in under a minute. The diff carries the detail.

Break each section into short paragraphs with a blank line between them, so it never reads as one block of text. Give each paragraph one idea in one or two sentences. A section with one idea is one paragraph.

Before you finish, read each sentence and ask what the reviewer loses without it. If the answer is nothing, cut it. Splitting a section into paragraphs is never a reason to add sentences.

- Don't restate the title.
- Don't walk through the changes file by file or commit by commit.
- Leave out how the problem was found, and any questions for reviewers. Raise those with the user in chat.

```markdown
### PROBLEM

[What is broken or wrong from the user's perspective]

### CAUSE

[Root cause in the code. What specifically is wrong and why]

### SOLUTION

[What was changed and how it fixes the cause]

### QA

- [ ] [What to check]
```

Include the QA heading only when you also write QA items under it, as checkboxes that list what to check. When you have no QA items to list, leave the QA heading out. Never add an empty QA heading or a placeholder for the user to fill in.

### Shape work

Use this template instead when the PR is one part of a shape: a planned series of PRs that builds one feature. A PR is shape work when the user says so, when its branch appears in a shape's `plan.md` in the Obsidian vault (`/Users/etao/.claude/local/Cycle <N>/<shape>/plan.md`), or when it stacks on another PR from the same series. A part of a feature usually has no broken behaviour and no root cause, so PROBLEM and CAUSE don't fit it.

```markdown
### SHAPE

[What the whole shape delivers, as a short summary of its requirements]

### WHAT

[What this PR adds or changes, described on its own terms]

### WHERE IT FITS

[Part N of M for <shape name>. What it uses from earlier parts, and what later parts build on it]

### QA

- [ ] [What to check]
```

The QA section follows the same rule as in the default template: include it only with QA items under it.

- SHAPE says what the finished shape gives users, taken from the shape's `plan.md`, `brain dump.md` and any linked shape doc. Every PR in the series uses the same SHAPE text, so write it once and reuse it.
- WHAT says what this PR adds or changes. Put each change in its own paragraph.
- WHERE IT FITS has one paragraph for what this part uses from earlier parts and one for what later parts build on it. Name earlier and later parts by what they do, not by PR number. PR numbers already appear in GitHub's base branch and stack, and they change if the series is split again.
- If a part has no visible effect on its own, say so in WHAT ("Nothing uses it yet") so the reviewer doesn't look for one.

## Footer

End every body, from either template, with this line after the last section and a blank line:

```markdown
*Ghost Written By <Model Name>*
```

Replace `<Model Name>` with the name of the model writing the body, such as `Claude Opus 5.5`. Keep the asterisks so GitHub renders the line in italics. Use this footer in place of any other attribution line, such as "Generated with Claude Code". When you rewrite an existing body, replace its old attribution line with this one.
