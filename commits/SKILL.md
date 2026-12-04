---
name: commits
description: "How to stage, message, and structure commits. Signed commits, imperative single-sentence messages, logical units."
---

Commits are the project's permanent record. Each one should build, make sense on its own, and tell a reader what happened and why. Canonical policy: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/review.md (see the Commits section). For signing release artifacts rather than commits, use `artifact-signing`.

## Ask first

Never commit without the user's explicit go-ahead. When the work looks ready, propose the commit (the message and what would go in it) and wait for their judgment. Readiness is the user's call: their review or sign-off may still be pending even when the diff looks finished to you. Asking costs one message; a premature commit costs a rewrite or a revert.

## Before staging

- Review your own diff first (`git status`, `git diff` for unstaged, `git diff --staged` for staged). Know exactly what you're about to record.
- Stage deliberately by file or hunk. Never blind `git add -A` / `git add .`: that's how stray files, debug leftovers, and secrets get committed.
- Scan staged content for things that don't belong: credentials, tokens, private keys, local config, generated artifacts, editor files, dead debug code.
- Check `git log` for the repo's message conventions and match them.

## Message format

- Imperative mood, single sentence where possible: `fix off-by-one in pagination cursor`, not `fixed bug` or a paragraph.
- Explain the why when it isn't obvious from the diff. The what is in the code; the message earns its length by carrying intent.
- No filler: no "update file", no WIP commits presented as finished work.

## Structure

- One logical change per commit in full-rigor projects: each commit builds and makes sense alone. If the diff does two things, split it (`git add -p` is your friend).
- Don't mix refactors with behavior changes in one commit; they review differently and bisect differently.
- Sequence matters: commits should tell the story of the change in order a reviewer would want to read it.

## Signing

- Commits are signed, always. If committing fails on signing, report it: a missing key setup is the user's to configure, not yours to bypass with `--no-gpg-sign` or config changes.
- If signing fails because the private key needs a passphrase you cannot enter (no agent can type into a keyring prompt it can't reach), don't just retry. Two options, in order:
  - Suggest the user run `ssh-agent` and `ssh-add -t <timeout>` (e.g. `ssh-add -t 1h ~/.ssh/id_ed25519`) so the key is cached and signing works without a passphrase prompt. If signing goes through GPG, the equivalent is letting `gpg-agent` cache the passphrase.
  - If that isn't wanted or doesn't apply, hand the commit to the user: give them the exact `git commit` command and message to run themselves rather than retrying or working around it.

## Merging

- Fast-forward for routine alignment; `--no-ff` merge commits reserved for changes where the history should record that something significant landed. Ceremony scales with significance.

## Pushing

- Commits stay local until the user says otherwise. Never push to a remote without explicit permission; pushing is a separate decision from committing and doesn't ride along with it.
- Never suggest, remind, or ask about pushing. The user tracks their own ahead-of-main state and pushes when they decide it's time. Silence is the default, even many commits ahead.

## Next in the chain

- The completion report accompanying the work carries a behavior report per `behavior` and a correctness report per `correctness`.
