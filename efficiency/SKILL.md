---
name: efficiency
description: "Write code that does only the work it needs: sensible data structures, no wasted I/O or allocations, bounded resources, and a minimal dependency footprint. Use alongside clean-code."
---

Efficient code does the work the task needs and no more. This is a writing-time habit paired with `clean-code`: choose a sensible shape before writing, avoid obvious waste, and keep the resource footprint small. When a measured bottleneck or a stated performance target exists, `optimization` owns the tuning work; this skill is about not building waste in from the start.

## Choose the shape before writing

- Pick the data structure and algorithm for the expected scale: use a set or map for membership and lookup, take one pass instead of nested scans, and avoid repeated sorting or recomputing the same value.
- Reach for the standard library or existing project code before writing a new utility or adding a dependency; see `dependencies` when a package is genuinely needed.
- Stream or iterate lazily when the whole collection does not need to exist at once. Load a full file or dataset only when the code actually needs it in memory.
- Batch work that crosses a boundary: group I/O, database queries, and network calls instead of paying a round trip per item (N+1).
- Check what happens at ten times and a thousand times the expected input. A shape that only works at the current size is a future rewrite.

## Avoid wasted work

- Do not compute values nobody uses, and do not repeat work that can be done once per operation.
- Cache only with a clear invalidation story; a cache that can serve stale data is a correctness bug.
- Keep buffers and queues bounded, and release files, locks, connections, and other resources on every path, including errors.
- Prefer the simplest structure that meets the requirement: fewer moving parts means less CPU, less memory, and less code to maintain.
- Avoid speculative features, options, and abstractions. Build what was asked for, fully, without extras.

## Where efficiency stops

- Correctness and clarity come first: never trade an edge case, an error path, or a readable structure for a marginal gain.
- No micro-tuning on a hunch. If you cannot name the cost (CPU, memory, I/O, dependency weight) and why it matters at the expected scale, keep the clear version.
- A measured bottleneck or a stated performance target? Invoke `optimization` for baseline, profile, and verified before/after numbers.
- Behavior-preserving restructuring? Invoke `refactor` for the workflow.

Related: `clean-code` for readability and idiom, `optimization` for measured tuning, `dependencies` for adding a package, `review` for catching resource leaks and waste in a diff, and `structure` for map-first changes.

## Next in the chain

- Code written? The post-edit checks follow: `review`, `correctness`, and `behavior` on the change.
- Measured bottleneck or performance target? Invoke `optimization`.
- New dependency on the table? Invoke `dependencies` before adding it.
