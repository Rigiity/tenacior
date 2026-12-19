---
name: gitlab
description: "Use the GitLab CLI (glab) for GitLab issues, merge requests, CI/CD, releases, and authentication."
---

Use `glab` for GitLab work instead of browser clicks or hand-rolled REST calls: issues, merge requests, CI/CD pipelines, releases, and project metadata. It works with GitLab.com, GitLab Dedicated, and GitLab Self-Managed, and detects the instance from Git remotes. Source material: https://docs.gitlab.com/cli/ and Rigiity's security guidelines (https://docs.rigiity.com/handbook/tech-protocols/security-guidelines#secrets).

## Authentication

- Run `glab auth login`. By default it stores credentials in the OS keyring when one is available; without a keyring, or with `--insecure-storage`, it writes plaintext to `~/.config/glab-cli/config.yml`. In CI it stores credentials in the config file instead of the keyring.
- Check with `glab auth status`. Pass `--hostname` for GitLab Dedicated or Self-Managed instances, and confirm the host before acting when multiple instances are configured.
- Do not pass tokens on the command line or paste them into chat. Environment variables such as `GITLAB_TOKEN` are for CI or automation, per `security`.

## Task commands

- Issues: `glab issue list`, `glab issue view`, `glab issue create`, `glab issue note`, `glab issue close`.
- Merge requests: `glab mr create`, `glab mr list`, `glab mr view`, `glab mr diff`, `glab mr note`, `glab mr approve`, `glab mr merge`.
- CI/CD: `glab ci status`, `glab ci list`, `glab ci view`, `glab ci trace`, `glab ci retry`; read the failing job's trace before reporting.
- Releases: `glab release list`, `glab release view`, `glab release create`, `glab release upload`.
- Missing subcommand: `glab api` with an endpoint; prefer a dedicated command when one exists.
- Outside a checkout or targeting another project: pass `-R group/project`.

## Guardrails

- Merging, closing issues, deleting branches, and publishing releases are externally visible actions. Confirm them with the user first.
- Do not put tokens in commands, files, or logs. If `glab auth status` shows an unexpected instance or account, stop and ask.

## Next in the chain

- General hoster rules and provider selection? `git-hosting`.
- Ready to commit or push? `commits`.
- Publishing release artifacts? `artifact-signing`.
- GitHub instead? `github`.
