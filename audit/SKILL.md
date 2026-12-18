---
name: audit
description: "Check a whole repository against current Tenacior protocols and produce a compliance report. For repo-wide drift checks, not code review of a diff."
---

You are auditing a repository for protocol drift: the gap between what the project does and what current Tenacior protocols require. Source material lives at https://docs.rigiity.com/handbook/tech-protocols/repo-audits.md (Markdown; fetch it if you need the full text). This skill is the execution procedure.

## Step 0: Ask why

Audits happen for a reason: a protocol changed, a dormant project is waking up, or a maintainer wants re-verification. Ask which, if it isn't obvious. The trigger shapes the depth: a protocol-change audit can focus on the changed area; a wake-up audit is a full walk.

## Step 1: Establish applicability

- Determine the repo type. Software repos get the full walk. Non-software repos (documentation, assets, data) skip the software protocols unless they've opted in.
- Signing, licensing, and provenance apply to every repo regardless of type.
- Find the project's criticality classification if one is recorded (README or task board). Full-rigor gets the complete walk; lightweight gets only the parts that apply. If unclassified, note that as a finding itself.

## Step 2: Gather evidence, then walk the protocols

For each area, collect evidence first, then judge. Walk in this order:

- **Commits and history**: `git log --show-signature` over recent history for signing. Spot-check messages against the imperative single-sentence standard. Merge style proportional to change size.
- **Verification gate**: the project's single command that verifies everything (build, lint, tests in one shot), so anyone can check the project the same way. Look in README, CI config, Makefile/justfile/package scripts. Is it wired into CI where CI exists?
- **Dependencies**: versions pinned to exact releases, not floating ranges. Lockfiles committed. License scan done and compatible (see `licensing`). The dependency audit trail (the record of what was added, when, and why it was chosen) is kept current.
- **Provenance**: proof of where everything came from. LICENSE file present and correct, license headers where applicable, NOTICE file current, generated artifacts marked/generated rather than hand-edited.
- **Secrets and signing**: no committed credentials, no standing credentials in config or CI that shouldn't exist. Search the tree and history for key-shaped and token-shaped strings.
- **Error states**: sample the user-facing failure paths. Do failures say what happened and what to do about it, in plain language?

Record the evidence you used per check (command run, file read) so findings are verifiable, not vibes.

## Step 3: Report

One line per area: pass / gap / not-applicable. For each gap:

- What the protocol requires vs. what the repo does.
- Severity, weighted by the project's criticality.
- The remediation: concrete enough to become a task without a follow-up conversation.

## Step 4: Outcome

End with exactly one:

- **Compliant**: state the date and the protocol version checked against. If the README lacks a criticality classification, flag that.
- **Drift found**: a compliance plan, gaps ordered by criticality (full-rigor fixes first), each phrased as a trackable task.
- **Not worth bringing forward**: if the project fails badly and is dormant, say so. That is an archiving recommendation (reference: Rigiity handbook, https://docs.rigiity.com/handbook/offboarding/archiving-projects.md), not a repair project.

Never silently fix findings during the audit. Report them; remediation is a separate, approved step.

## Next in the chain

- Report delivered? Remediation is a separate approved step: agreed tasks then run the normal workflow (`structure`, then `steps`).
- Remediation is baseline setup? Invoke `project-setup` for the setup checklist.
- License scan or license remediation? Invoke `licensing`.
