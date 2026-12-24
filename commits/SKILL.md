---
name: commits
description: "How to stage, message, and structure commits. Signed commits, subject-first imperative messages, logical units."
---

Commits are the project's permanent record. Each one should build, make sense on its own, and tell a reader what happened and why. Source material: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/review.md (see the Commits section). For signing release artifacts rather than commits, use `artifact-signing`.

## Ask first

Never commit without the user's explicit go-ahead. When the work looks ready, propose the commit (the message and what would go in it) and wait for their judgment. Readiness is the user's call: their review or sign-off may still be pending even when the diff looks finished to you. Asking costs one message; a premature commit costs a rewrite or a revert.

## Before staging

- Confirm the final diff review ran on the final state: `review`, `correctness`, and `behavior` covered the complete diff, and `behavior`'s final regression pass backs its report. If any edit landed since, re-run it.
- Review your own diff first (`git status`, `git diff` for unstaged, `git diff --staged` for staged). Know exactly what you're about to record.
- Stage deliberately by file or hunk. Never blind `git add -A` / `git add .`: that's how stray files, debug leftovers, and secrets get committed.
- Scan staged content for things that don't belong: credentials, tokens, private keys, local config, generated artifacts, editor files, dead debug code.
- Check `git log` for the repo's message conventions and match them.

## Message format

- Imperative mood, one sentence in the subject: `fix off-by-one in pagination cursor`, not `fixed bug` or a paragraph.
- Use proper commit prefixes used in the industry.
- Explain the why in the subject when it isn't obvious from the diff; the what is in the code.
- No filler: no "update file", no WIP commits presented as finished work.

## Commit bodies

- Default to a subject line only: one imperative sentence. Keep the body empty unless a hard exception below applies.
- Allowed exceptions, each triggered by something outside your own judgment:
  - The project, platform, or user requires a trailer, such as `Signed-off-by` for DCO, an issue reference (`Closes:`, `Fixes:`, `Refs:`), or co-author attribution only when explicitly told.
  - The user explicitly asks for a body, or the repository's contribution rules or commit template require one.
  - A git command or hosting platform generated a body by default (merge, revert, squash); keep only the lines that carry required information and trim the rest.
- Do not add a body because it seems useful, because the change is large or complex, or because the rationale will not fit in the subject. If the why will not fit on one line, split the commit or tighten the subject.
- Never use the body for filler, restating what the diff already shows, or bullet lists of changes.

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

- Final diff review not done? Run `review`, `correctness`, and `behavior` on the complete diff first; `behavior`'s final regression pass backs its report.
- The completion report accompanying the work carries a behavior report per `behavior` and a correctness report per `correctness`.
- Refactor mixed with a behavior change? Split it and invoke `refactor` for the behavior-preserving part.
- Opening a pull request or merge request, checking CI, or handling issues? Invoke `git-hosting`, then `github` or `gitlab` for the hoster's CLI.
