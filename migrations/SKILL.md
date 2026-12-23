---
name: migrations
description: "Change database schemas and backfill data safely: expand/contract, compatibility, lock awareness, rehearsal, and rollback."
---

Schema changes are production events even when the code diff is small. A safe migration keeps old and new code working together, moves data in bounded steps, and has a way back. Use this skill when changing database schemas, indexes, constraints, or backfilling data. Deployment and rollback procedure follows Rigiity's Deployment Safety protocol: https://docs.rigiity.com/handbook/tech-protocols/deployment-safety.md. Migration-specific guidance is independent.

## Expand, migrate, contract

- Expand first: add nullable columns, new tables, and indexes without breaking old code or old data.
- Dual-write or dual-read while both shapes coexist; feature-flag the cutover when readers or writers need to switch.
- Backfill in batches with keyset pagination, modest batch sizes, throttling, progress markers, and resumability.
- Contract last: drop old columns, tables, or constraints only after every reader and writer uses the new shape and the previous deploy has drained.

## Compatibility and safety

- Old and new application versions must work against the schema during a rolling deploy. Never require a code and schema change to land at the same instant unless the project accepts a maintenance window.
- Make migrations idempotent and retry-safe; record applied versions and never edit an already-applied migration in place.
- Know the database's lock behavior before running DDL: some changes take an exclusive lock or rewrite the table. Use concurrent index creation, add constraints as not valid then validate separately where the engine supports it, and set lock timeouts where available.
- Keep transactions short; do not run a large backfill in one transaction.
- Check project and engine documentation for exact syntax and limits; do not guess lock behavior.

## Test and rehearse

- Test migrations against a copy with production-like data volume, not just an empty schema.
- Verify the backfill: row counts, checksums or sampled invariants, and application reads through the new path.
- Prepare a rollback or roll-forward plan before starting, including whether rolling back loses data written after the migration. Rehearse it on paper or in staging.
- Take a backup or snapshot before destructive changes; treat the migration as a release event.

## Observe and coordinate

- Monitor backfill progress, replication lag, error rates, and lock waits while the migration runs.
- Coordinate the deploy order and runbook with `release`; a schema migration spans more than one deploy when expand/contract is done properly.
- If something goes wrong, `incident-response` owns the stabilization and rollback path.

## Next in the chain

- Migration plan? Put it through `steps` and carry the rollout and rollback into the release checklist via `release`.
- Behavior or contract changed? `behavior` and `correctness` apply; update tests with `writing-tests`.
- Personal data in the schema or backfill? `security` privacy rules apply.
