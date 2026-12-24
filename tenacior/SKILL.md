---
name: tenacior
description: "Always use this. Index of the Tenacior reliability protocols and when to invoke each skill in this pack."
---

Tenacior protocols, created by Rigiity (https://rigiity.com). Using them implies no affiliation, endorsement, or responsibility by Rigiity.

These protocols are an open reliability workflow for software projects. Follow them strictly. The Rigiity handbook at https://docs.rigiity.com is the public source material behind them and is written for Rigiity's teams; read it as the standard behind these skills. Not every skill has a corresponding handbook page; some are independent, self-contained practices. Fetch any page as Markdown by appending `.md` to its URL, and see the full index at https://docs.rigiity.com/llms.txt.

Day-to-day behavior rules live in the always-on `AGENTS.md`; this skill carries the protocol index.

## Skill index

Mandatory situational invocations: every entry below is a required check. When its situation applies, invoking the skill is compulsory; if the skill is already loaded in the current context, follow its instructions directly instead of invoking it again, since reloading wastes context. Re-evaluate at every step rather than deciding once at the start, since situations change as work progresses.

| Situation | Skill |
|---|---|
| Planning a task before writing code | `steps` |
| Need a map of the project: files, call chains, toolchain | `structure` |
| Starting a new project or setting up a repository baseline | `project-setup` |
| Restructuring code or directories without changing behavior | `refactor` |
| Reviewing a diff or commit for bugs | `review` |
| Verifying a task you just finished was done correctly | `correctness` |
| Reporting whether a change altered behavior; final before/after regression pass on the diff | `behavior` |
| Checking a whole repository against the project's protocols whenever a compliance check is needed | `audit` |
| Tracking down a bug's root cause when an issue is pointed out or occurs | `debugging` |
| Writing or editing tests for code | `writing-tests` |
| Checking whether existing tests verify anything | `rotten-tests` |
| Verifying a suite catches deliberate breakage | `mutation-checks` |
| Adding property-based or fuzz tests; hardening parsers, protocol handlers, or untrusted input | `fuzzing` |
| Making commits or structuring history; whenever you are about to commit changes | `commits` |
| Working with issues, pull requests or merge requests, CI checks, releases, or authentication on a Git hoster | `git-hosting` |
| Working on GitHub tasks or with the `gh` CLI | `github` |
| Working on GitLab tasks or with the `glab` CLI | `gitlab` |
| Signing or verifying release artifacts; any work in the context of signing artifacts | `artifact-signing` |
| Preparing a release, version bump, changelog, deprecation, or release checklist | `release` |
| Evaluating whether to add a dependency; when considering or adding a new dependency, so the audit happens before it lands | `dependencies` |
| Choosing a project license or checking dependency licenses | `licensing` |
| Designing, writing, or improving error messages | `error-ux` |
| Security hygiene: secrets, signing, hardening, threat modeling, privacy; after writing security-critical code | `security` |
| Using, choosing, or experimenting with cryptography: encoding, encryption, hashing, signatures, key exchange, or custom crypto | `cryptography` |
| Hunting vulnerabilities by thinking like an attacker, and when asked for a security scan | `vulnerability-audit` |
| Verifying real-world facts before relying on them: before answering any query that mentions real-world information, tools, libraries, or events, and when confused on method signatures or library usage | `research` |
| Performing calculations that require precision, or when a numeric result lands in code, docs, tests, or an answer | `math` |
| Handling production incidents: when something production-like is broken or degraded for real users | `incident-response` |
| Adding logging, metrics, tracing, health checks, or preparing a service for production | `observability` |
| Making working code measurably faster or leaner against a target: when performance is a stated requirement or a bottleneck is measured | `optimization` |
| Writing throwaway experiments or one-off utility scripts | `probing` |
| Writing or refactoring code, keeping it clean and idiomatic | `clean-code` |
| Writing or editing code, keeping resource use lean alongside clean-code: sensible data structures, no wasted work, minimal dependencies | `efficiency` |
| Writing, reviewing, or debugging concurrent, parallel, or async code | `concurrency` |
| Changing database schemas, indexes, or backfilling data | `migrations` |

New skills land over time; if an index entry names one your copy doesn't have, check the directory before relying on it.
