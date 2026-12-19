---
name: github
description: "Use the GitHub CLI (gh) for GitHub issues, pull requests, checks, releases, and authentication."
---

Use `gh` for GitHub work instead of browser clicks or hand-rolled REST calls: issues, pull requests, reviews, checks, releases, and repository metadata. It uses the credentials from `gh auth login` and infers the repository from the current Git checkout. Source material: https://cli.github.com/manual/ and Rigiity's security guidelines (https://docs.rigiity.com/handbook/tech-protocols/security-guidelines#secrets).

## Authentication

- Run `gh auth login` once per host. The default web flow stores the token in the OS credential store; when no credential store is available, `gh` falls back to a plaintext file. Check with `gh auth status`, and use `gh auth setup-git` when Git needs the same credentials for push and pull.
- Do not pass tokens with `--with-token` or `GH_TOKEN` for interactive work. Environment tokens are for CI or automation, per `security`.
- For multiple accounts or GitHub Enterprise hosts, use `gh auth switch` and the `--hostname` flag, and confirm the active account before acting.

## Task commands

- Issues: `gh issue list`, `gh issue view`, `gh issue create`, `gh issue comment`, `gh issue close`.
- Pull requests: `gh pr create`, `gh pr list`, `gh pr view`, `gh pr diff`, `gh pr checks`, `gh pr status`, `gh pr review`, `gh pr merge`.
- CI: `gh pr checks --watch` or `gh run list` / `gh run view` / `gh run watch`; open the failing job's log before reporting.
- Releases: `gh release list`, `gh release view`, `gh release create`, `gh release upload`.
- Missing subcommand: `gh api` with an endpoint; prefer a dedicated command when one exists.
- Outside a checkout: pass `-R owner/repo` to select the repository.

## Guardrails

- Merging, closing issues, deleting branches, and publishing releases are externally visible actions. Confirm them with the user first.
- Do not put tokens in commands, files, or logs. If `gh auth status` shows an unexpected account or host, stop and ask.

## Next in the chain

- General hoster rules and provider selection? `git-hosting`.
- Ready to commit or push? `commits`.
- Publishing release artifacts? `artifact-signing`.
- GitLab instead? `gitlab`.
