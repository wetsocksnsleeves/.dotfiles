---
name: neon
description: Rewrite Claude's previous response (or a draft reply) in plain English with Gemini 4 Neon through the Cursor CLI in headless mode, then show Neon's version as the reply. Use whenever the user runs /neon or says the last reply was gibberish, too dense or hard to follow. Also use on your own, before sending, when the reply is a long explanation of genuinely convoluted code, of an old and established architecture, of the Rosters SPA or other React code, or is a summary or step-by-step walkthrough the user asked you to explain. Not for short answers, status updates, code edits or command output.
---

# Neon: plain-English rewrite via Gemini 4 Neon

The user finds Claude's explanations hard to follow. This skill sends a reply to Gemini 4 Neon through `cursor-agent` and shows Neon's rewrite in its place. A second model edits the text, so do not paraphrase, tidy or summarize the text before or after the call.

Neon is a third-party model, so each call is charged to the user's Cursor third-party usage. There is no usage pre-check. Run the call and report whatever error the CLI returns.

## Which text to rewrite

- **Invoked by the user** (`/neon`, or "that was gibberish"): if the arguments contain text, rewrite that. Otherwise rewrite your most recent substantive response, the one before the user invoked the skill. Copy it word for word from the conversation, including code blocks.
- **Invoked on your own**: write the full reply you were about to send as a draft. Do not show the draft to the user. Rewrite the draft.

## How

1. Write the text verbatim to `neon-input.md` in the scratchpad directory with the Write tool. Do not use shell echo, which can mangle quoting.

2. Run the script with a timeout of at least 180000 ms:

   ```bash
   ~/.claude/skills/neon/bin/rewrite <scratchpad>/neon-input.md
   ```

   The default model is `gemini-4-neon-medium`. A second argument picks another, such as `gemini-4-neon-low` for speed or `gemini-4-neon-high` for a very tangled reply. A call takes about 30 seconds, most of it CLI startup.

3. Reply with the script's output verbatim, followed by this line on its own:

   `re-written by Gemini Neon, sir.`

   Add nothing else. Text you add brings back the voice the user asked to remove. Do not apply unslop or any other edit to Neon's output.

## If the call fails

The script prints a first line starting with `NEON_ERROR:` followed by what `cursor-agent` returned, and exits non-zero. Typical causes are an expired login (fix with `cursor-agent login`), usage or spend limits on third-party models, a model name that no longer exists (`cursor-agent models` lists them), or a network error.

- **Invoked by the user**: show the error in one or two lines with the likely fix. Do not substitute your own rewrite unless the user asks for one, and label it as yours if you do.
- **Invoked on your own**: send your draft as the reply, then add one line saying the Neon rewrite failed and why.
