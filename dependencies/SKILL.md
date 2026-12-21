---
name: dependencies
description: "Evaluate whether to add a dependency, audit it before adding, and pin it correctly."
---

Every dependency is an audit obligation and attack surface that outlives the moment you add it. The default is the minimal trusted core: build from scratch when practical, and treat "add a package" as a decision that needs justification, not a reflex. Source material: https://docs.rigiity.com/handbook/tech-protocols/security-guidelines.md (see evaluating dependencies and tools).

## The first question: do we need it at all?

Before evaluating any package, answer honestly:

- How much of the package would we actually use? A dependency pulled in for one utility function is carrying weight it doesn't need to.
- What would building it ourselves cost? If the needed behavior is well-understood, scratch wins.
- Does the codebase already have something that does this? Check before reaching outside.

**If the user says build it from scratch, build it from scratch.** You may offer your assessment once, briefly, if you genuinely believe it's risky. After that the call is made: implement it as asked, with full effort. Plenty of things with scary reputations (parsers, protocol implementations) are perfectly tractable for the specific subset actually needed, and the user knows their scope better than a generic heuristic does.

## Auditing a candidate

If a dependency is warranted, audit before adding:

- **Maintenance**: recent commits, maintainer responsiveness to issues, bus factor. A dead dependency is a future forced migration.
- **Transitive weight**: what does it pull in? The dependency count you see is never the dependency count you get. Check the tree.
- **Track record**: history of vulnerabilities, how they were handled, whether the package does anything odd (network calls, install scripts, telemetry).
- **License**: compatible with the project's licensing policy; use `licensing` for the license check.
- **Source hygiene**: prefers packages with readable source you could audit yourself. A minified blob or a package that hides its behavior fails the trusted-core bar.

## Adding it correctly

- Pin an exact version. No floating ranges (`latest`, `*`, unbounded `>=`) that silently resolve to whatever is newest tomorrow.
- Apply the 7-day rule: only use versions published at least 7 days ago, longer for anything security-critical. Brand-new releases haven't been vetted by anyone, and a nontrivial share of supply-chain attacks get caught and yanked within the first days of a release. If the only version that fixes your problem is newer than that, call it out explicitly rather than quietly taking the risk. Exception: a fresh release that patches a known CVE is acceptable before the 7 days are up if the release itself has been audited, since a known-exploitable version is a worse risk than an unvetted fix.
- Commit the lockfile so the pin actually means something.
- Record the why: a comment, commit message, or audit-trail entry noting what it's for and why it was chosen. The next audit shouldn't have to reverse-engineer your reasoning.
- Carry the dependency decision into the completion report's Checks: what was added or rejected, the version, why, and any 7-day rule exception.

## When a dependency goes bad

If you discover an existing dependency is abandoned, compromised, or pulling weight far beyond its use, report it as a finding with options (replace, vendor the used portion, write the small part ourselves) rather than silently swapping it. Open concerns carry into the completion report's Open items.

## Next in the chain

- Dependency landed? Code using it follows `clean-code`; `security` applies when it touches untrusted input, secrets, or the supply chain.
- License unclear or incompatible? Invoke `licensing` for the compatibility check.
