---
name: concurrency
description: "Write and verify concurrent, parallel, and async code safely: shared state, synchronization, cancellation, race detection, and deterministic tests."
---

Concurrency bugs are timing-dependent and survive ordinary tests. The safe path is to minimize shared mutable state, make ownership and ordering explicit, and test schedules instead of hoping one run covers them. Use this skill when designing, reviewing, or debugging concurrent, parallel, or async code. The `review` skill's concurrency check covers the shared-state guard audit; this skill covers design and verification.

## Design for isolation

- Prefer message passing, ownership transfer, and immutable data over shared mutable state. Shared state is the bug surface.
- Give each piece of state one owner, and make lock ownership, ordering, and lifetimes explicit.
- Do not hold locks across I/O, network calls, blocking waits, or await points.
- When multiple locks are unavoidable, define a lock order and document it next to the locks.
- Bound queues and buffers, and define backpressure and overflow behavior.
- Make cancellation and timeouts explicit: every wait needs a way out, and cleanup must run on every path.

## Primitives and invariants

- Use established synchronization primitives from the standard library or a vetted library. Do not hand-roll lock-free algorithms without a strong reason and a proof.
- Atomics require reasoning about memory ordering; document the ordering choice and why it is sufficient.
- Document the invariants that locks, atomics, or ownership rules protect, and where they can be checked.
- Watch for check-then-act races (TOCTOU), lazy initialization, and state read before a guard is taken.

## Async pitfalls

- Never block the event loop or executor with synchronous I/O or CPU-heavy work.
- Do not fire and forget tasks unless their failure is handled and observed; track and await spawned work.
- Treat callbacks, timers, and cancelled tasks as concurrent code: they can mutate state after a guard or after the caller moved on.
- Verify error and cancellation paths: a cancelled task must release its resources and leave shared state consistent.

## Testing and tools

- Write deterministic tests for single-threaded behavior first, then add stress tests that repeat the concurrent path with varied schedules.
- Prefer schedule-exploration or model-checking tools for critical primitives (for example Loom or language-specific model checkers); they explore interleavings ordinary tests miss.
- Race detectors are evidence, not proof: ThreadSanitizer, Helgrind, and similar tools miss schedule-dependent races and have false positives. Run them, read the reports, and still reason about the schedule.
- Test cancellation, timeouts, shutdown, and error paths under concurrency, not just the happy path.
- Keep stress tests bounded and deterministic enough for CI; a flaky timing test is a defect, per `writing-tests`.

## Next in the chain

- Concurrency bug reproduced? `debugging` finds the root cause; add a regression or stress test via `writing-tests`.
- Tests written? Scan with `rotten-tests`, prove with `mutation-checks` where practical, then post-edit checks (`review`, `correctness`, `behavior`).
- Measuring contention or throughput? `optimization` measures before tuning.
- Handling untrusted input across threads? `security` applies.
