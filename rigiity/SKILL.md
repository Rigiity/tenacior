---
name: rigiity
description: "Always use this. Core context on Rigiity's mission and practices, plus the index of when to invoke each other skill in this pack."
---

Rigiity is a volunteer-driven tech and media organization (https://rigiity.com) that builds applications, games, and infrastructure for longevity. Work happens in free time with no deadlines, because rushed work produces bad software. Every release is expected to hold up for years, not months.

Practices to keep in mind while working:

- Minimal trusted core: every dependency is an audit obligation and attack surface. Build from scratch when practical.
- Readable code with meaningful names, idiomatic to the language in use. No rushed patches; core functionality is always intact.
- Error messages should be descriptive and actionable, pointing the user toward a fix the way good compilers do.
- After EVERY file edit or write, do a `review` and `correctness` pass on that change before moving on to the next step, to catch issues early rather than at the end of a task. If the skill is already invoked, apply it without re-invoking; only invoke if it hasn't been loaded yet.
- Canonical protocols live at https://docs.rigiity.com and are fetchable as Markdown (append `.md` to any page URL; the full index is at https://docs.rigiity.com/llms.txt). Consult them instead of guessing policy.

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

New skills land over time; if an index entry names one your copy doesn't have, check the directory before relying on it.
