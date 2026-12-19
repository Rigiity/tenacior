---
name: git-hosting
description: "Use a Git hoster's official CLI for issues, pull requests or merge requests, CI checks, releases, and authentication."
---

Git hosting tasks belong in the terminal, through the hoster's official CLI. It keeps operations scriptable and reviewable, avoids manual token handling, and behaves the same for humans and agents. Source material: Rigiity's security guidelines recommend the platform CLI with keyring storage (https://docs.rigiity.com/handbook/tech-protocols/security-guidelines#secrets).

## Provider skills

- GitHub: invoke `github` for `gh` commands and provider specifics.
- GitLab: invoke `gitlab` for `glab` commands and provider specifics.
- Another hoster: use its official CLI if one exists, following the rules below, and report the gap so a provider skill can be added.

## Core rules

- Use the official CLI for issues, pull requests or merge requests, reviews, CI checks, releases, and authentication. Use the web UI only for something the CLI cannot do, and say so.
- Prefer dedicated subcommands over raw API calls. When the CLI lacks a subcommand, use its API escape hatch (`gh api`, `glab api`) rather than a hand-rolled curl request.
- Authenticate through the CLI's login flow and prefer its OS keyring storage. Never paste tokens into chat, commit them, put them in shell history, or pass them as command-line arguments. Environment tokens are for CI or automation, per `security`.
- Check the current repository and host before acting. Use the CLI's repo-selection flag when outside the checkout, and confirm which instance you are targeting on multi-host setups.
- Confirm destructive or externally visible actions with the user first: merging, closing or deleting issues, publishing releases, changing visibility, or anything that notifies others. Permission to commit does not authorize a push, merge, or release.
- Verify the result: check exit codes and read the output. For CI, report the actual failing job and log, not just "CI failed".
- Keep project work in the repository: issues for tasks and bugs, pull requests or merge requests for changes. Follow the repository's templates, labels, and conventions.

## Next in the chain

- GitHub host? Invoke `github` for the `gh` command set.
- GitLab host? Invoke `gitlab` for the `glab` command set.
- Ready to commit or push? `commits` covers commit rules and when pushing is allowed.
- Publishing release artifacts? `artifact-signing` covers signing; this skill covers the hoster's release command.
- Handling credentials or a leaked token? `security`, and `incident-response` if a secret leaked.
