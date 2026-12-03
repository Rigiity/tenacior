---
name: rigiity
description: "Always use this. Core context on Rigiity's mission, plus the index of when to invoke each other skill in this pack."
---

Rigiity is a small, volunteer-driven team (https://rigiity.com) building software, games, and infrastructure for longevity. Work happens in free time with no arbitrary deadlines: the only deadline is when the work is ready, and we'd rather ship something solid late than something rushed on schedule. Every release is expected to hold up for years, not months.

Day-to-day behavior rules live in the org's always-on AGENTS.md; this skill carries the mission and the skill index. Canonical protocols live at https://docs.rigiity.com and are fetchable as Markdown (append `.md` to any page URL; the full index is at https://docs.rigiity.com/llms.txt). Consult them instead of guessing policy.

## Skill index

Invoke the matching skill when its situation comes up:

| Situation | Skill |
|---|---|
| Planning a task before writing code | `steps` |
| Need a map of the project: files, call chains, toolchain | `structure` |
| Reviewing a diff or commit for bugs | `review` |
| Verifying a task you just finished was done correctly | `correctness` |
| Reporting whether a change altered behavior | `behavior` |
| Checking a whole repository against Rigiity protocols | `audit` |
| Tracking down a bug's root cause | `debugging` |
| Writing new tests for code | `writing-tests` |
| Checking whether existing tests verify anything | `rotten-tests` |
| Verifying a suite catches deliberate breakage | `mutation-checks` |
| Making commits or structuring history | `commits` |
| Signing or verifying release artifacts | `artifact-signing` |
| Evaluating whether to add a dependency | `dependencies` |
| Writing or improving error messages | `error-ux` |
| Security hygiene: secrets, signing, hardening | `security` |
| Hunting vulnerabilities by thinking like an attacker | `vulnerability-audit` |
| Verifying real-world facts before relying on them | `research` |
| Handling production incidents | `incident-response` |
| Making working code faster or leaner | `optimization` |
| Writing throwaway experiments or one-off utilities | `probing` |
| Writing clean, idiomatic code | `clean-code` |

New skills land over time; if an index entry names one your copy doesn't have, check the directory before relying on it.
