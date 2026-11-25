---
name: cool-words
description: Generate words and names tuned to a given context (a project name, a handle, a theme, a band, a character, a codebase, a mood) in the user's two tastes - ornate words like cathedral, gothic, celestial, gorgoroth, vestigial, and scruffy run-together compounds like wetsocksnsleeves, nutsnbolts, moldycigarettes, ciggyntoast. Use when the user invokes /cool-words, asks for "cool words", "words for X", naming ideas, handle or username ideas, or wants vocabulary for a theme.
---

# Cool words

Generate words the user will find cool, filtered through a specific context.

## Arguments

`/cool-words [ornate|scruffy] [context]`

- **style** (optional): `ornate` or `scruffy`, described below. If omitted, pick the one the context points to (a gothic band name leans ornate, a username or a silly side project leans scruffy). If the context doesn't point either way, give a section of each.
- **context**: what the words are for: a theme ("deep sea"), a use ("names for a CLI tool"), a feeling ("cold and abandoned"), or a domain ("networking terms"). If empty, generate a general mixed list in the user's taste.

## The user's taste

The user likes two different styles. Keep them apart; a list that blends them into "ornate but silly" fits neither.

### Ornate

Words the user has said they like:

- cathedral
- gothic
- celestial
- gorgoroth
- vestigial

What these have in common, and what to aim for:

- **Weight and sound.** Multi-syllable, sonorous, often with hard consonants or a rolling rhythm (gor-go-roth, ca-the-dral). Words that feel good to say aloud.
- **Ancient, sacred, or monumental.** Medieval architecture, religion, ritual, ruins, things built to outlast people.
- **Dark or vast.** Shadow, decay, the cosmos, the void, mythic evil. Not cute, not cheerful.
- **Remnant and residue.** Things left over from something larger or older (vestigial).
- **Real vocabulary plus invented-sounding names.** Latinate/Greek terms sit next to fantasy proper nouns (Gorgoroth is Tolkien). Both are in scope: real words, mythological and literary names, and archaic or obscure terms.

Avoid: corporate or startup words, generic fantasy filler ("epic", "legendary"), words that are only cool because they are long, and anything already in the list above.

### Scruffy

Words the user has said they like:

- wetsocksnsleeves
- nutsnbolts
- moldycigarettes
- ciggyntoast

What to aim for:

- **Plain, everyday nouns.** Short words for ordinary, slightly grim, domestic things: damp clothes, cold toast, ashtrays, leftovers, bus stops, cheap food, bad weather. Nothing grand or clever.
- **Silly and human.** The humour is affectionate and deadpan, the kind of thing a person mutters about their own life. Mildly gross or sad is good; mean or shocking is not.
- **"n" for "and".** Two things joined with a bare `n` and no spaces: `socks n sleeves` becomes `socksnsleeves`, `ciggy n toast` becomes `ciggyntoast`. Pairs that already sound like a set phrase work best (nuts and bolts, fish and chips), or a mismatched pair that tells a small story (ciggy and toast is someone's breakfast).
- **Or an adjective on a noun.** `moldy` + `cigarettes`. The adjective makes the noun worse or sadder.
- **All lowercase, all run together.** No capitals, hyphens, underscores, or numbers.
- **Slang and informal spellings are fine.** ciggy, brekkie, soggy, crusty.

Check each one reads unambiguously when run together. If the `n` lands next to another n, or a word boundary is hard to see (`pennnapkins`), swap a word rather than ship something nobody can parse.

Avoid: puns, pop-culture references, words chosen to sound edgy, and anything already in the list above.

## How to generate

1. Pick the style (or both) as described under Arguments.
2. Read the context and pick 3 to 5 angles that connect it to that style. For an ornate "database", angles might be: archives and reliquaries, geology and strata, memory and ossuaries, cartography. For a scruffy "home server", angles might be: the cupboard it lives in, cables and dust, things that hum and get warm.
3. Generate 25 to 40 candidates across those angles. For ornate, mix registers: common-but-strong words, obscure real words, and proper nouns from myth, literature, astronomy, or history. For scruffy, mix `n` pairs with adjective-noun compounds.
4. Cut anything weak. Every word that stays should be something the user would plausibly add to their list.

## Output format

Group by angle. One line per word, with the word in bold.

- **Ornate:** follow it with a short definition or origin, and how it fits the context when that isn't obvious.
- **Scruffy:** follow it with the words it is built from, only when they are hard to see. Don't explain the joke.

```
### Reliquary and archive
- **ossuary**: a chamber for bones; fits a store of deleted records
- **palimpsest**: a manuscript scraped and rewritten, older text still visible beneath

### The cupboard
- **dustnfans**
- **warmshelf**
```

End with a short **Picks** line naming the 3 to 5 strongest words for the context.

Keep the output to the list. No preamble about what makes a word cool.
