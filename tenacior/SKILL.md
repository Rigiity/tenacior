---
name: tenacior
description: "Always use this. Index of the Tenacior reliability protocols and when to invoke each skill in this pack."
---

Tenacior protocols, created by Rigiity (https://rigiity.com). Using them implies no affiliation, endorsement, or responsibility by Rigiity.

These protocols are an open reliability workflow for software projects. Follow them strictly. The Rigiity handbook at https://docs.rigiity.com is the public source material behind them and is written for Rigiity's teams; read it as the standard behind these skills. Not every skill has a corresponding handbook page; some are independent, self-contained practices. Fetch any page as Markdown by appending `.md` to its URL, and see the full index at https://docs.rigiity.com/llms.txt.

Day-to-day behavior rules live in the always-on `AGENTS.md`; this skill carries the protocol index.

## Skill index

Invoke the matching skill when its situation comes up. If the skill is already loaded in the current context, follow its instructions directly instead of invoking it again, since reloading wastes context.

| Situation | Skill |
|---|---|
| Planning a task before writing code | `steps` |
| Need a map of the project: files, call chains, toolchain | `structure` |
| Starting a new project or setting up a repository baseline | `project-setup` |
| Refactoring code or reorganizing directories without changing behavior | `refactor` |
| Reviewing a diff or commit for bugs | `review` |
| Verifying a task you just finished was done correctly | `correctness` |
| Reporting whether a change altered behavior | `behavior` |
| Checking a whole repository against the project's protocols | `audit` |
| Tracking down a bug's root cause | `debugging` |
| Writing or editing tests for code | `writing-tests` |
| Checking whether existing tests verify anything | `rotten-tests` |
| Verifying a suite catches deliberate breakage | `mutation-checks` |
| Making commits or structuring history | `commits` |
| Working with issues, pull requests or merge requests, CI checks, releases, or authentication on a Git hoster | `git-hosting` |
| Working on GitHub tasks or with the `gh` CLI | `github` |
| Working on GitLab tasks or with the `glab` CLI | `gitlab` |
| Signing or verifying release artifacts | `artifact-signing` |
| Evaluating whether to add a dependency | `dependencies` |
| Choosing a project license or checking dependency licenses | `licensing` |
| Writing or improving error messages | `error-ux` |
| Security hygiene: secrets, signing, hardening | `security` |
| Hunting vulnerabilities by thinking like an attacker | `vulnerability-audit` |
| Verifying real-world facts before relying on them | `research` |
| Performing calculations that require precision | `math` |
| Handling production incidents | `incident-response` |
| Making working code faster or leaner | `optimization` |
| Writing throwaway experiments or one-off utilities | `probing` |
| Writing clean, idiomatic code | `clean-code` |

New skills land over time; if an index entry names one your copy doesn't have, check the directory before relying on it.
