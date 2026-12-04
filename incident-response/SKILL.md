---
name: incident-response
description: "Handle production incidents: stabilize first, diagnose at the root, verify the fix, and close with a blameless postmortem."
---

An incident is anything production-like that is broken or degraded for real users. The order of operations is fixed: stabilize, then diagnose, then fix, then learn. Reaching for the clever fix while users are bleeding is how incidents get worse.

## Phase 1: Stabilize

- Stop the bleeding first: roll back, fail over, disable the feature, shed load. The fastest safe path back to service wins over the elegant one.
- Prefer reversible actions, and say what you are doing and why as you go, so anyone joining mid-incident can follow. Standing safety rules still apply: irreversible or destructive actions get explicit confirmation, incident or not.

## Phase 2: Diagnose

- Capture evidence before it disappears: logs, metrics, timestamps, and what changed recently (deploys, config, traffic).
- Correlate with the newest delta first; most incidents are caused by the most recent change. Diff the deploy before reaching for exotic theories.
- Form one hypothesis at a time and test it against evidence, per the `debugging` skill.

## Phase 3: Fix and verify

- Fix the root cause once users are safe, not the symptom. Watch the actual recovery: errors clearing, latency returning, queues draining.
- Confirm the fix survives the original trigger (retry the traffic, replay the job) before declaring victory.

## Phase 4: Report and learn

- Report with a timeline: what broke, when, the impact, and what fixed it, written plainly enough that someone off-shift understands.
- Blameless postmortem: the question is what let the failure happen, never who. Every incident closes with at least one concrete hardening step, or an explicit statement that none is warranted.

Related: `debugging` for root-cause discipline, `security` for suspected compromises, `artifact-signing` when a bad artifact was the cause.

## Next in the chain

- Incident closed? The permanent fix follows the normal bar: regression test via `writing-tests`, post-edit checks (`review`, `correctness`, `behavior`), `commits` for the record, and the postmortem's hardening step becomes a tracked task.
