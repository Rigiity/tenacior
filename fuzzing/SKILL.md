---
name: fuzzing
description: "Find bugs with generated inputs: property-based tests, fuzz targets, shrinking, triage, and bounded CI runs."
---

Example-based tests check the cases you thought of. Generated-input testing checks the cases you did not. Property-based tests assert invariants over generated values, and fuzzers drive parsers, protocol handlers, and other untrusted-input surfaces with coverage-guided inputs. Use this skill alongside `writing-tests` when the change accepts untrusted input or has clear invariants. Source material: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/testing.md (general testing bar; fuzzing and property-based specifics are independent).

## When to reach for it

- Parsers, decoders, protocol handlers, file formats, serializers, input validators, and any code that consumes untrusted input.
- Pure functions or data structures with clear invariants: round-trip, idempotence, ordering, conservation, or agreement with a simple oracle.
- State machines and command processors where sequences of operations matter.

## Property-based tests

- Test properties, not examples: round-trip encode/decode, invariants that must hold, agreement with a reference implementation, idempotence, and never crashing on valid input.
- Choose generators that produce valid inputs first, then add invalid and boundary values; keep shrinking enabled so failures arrive small.
- Record seeds for failures and keep the minimized failing input as a regression test.
- Keep properties deterministic and independent of ambient state; a property that flakes is a bug in the test or the code.
- Small input counts can already find a lot: mutation-testing evidence shows most mutations are caught within the first 20 generated inputs, so start small and scale where it pays.

## Fuzz targets

- Write a small harness that feeds bytes or structured inputs to one entry point and fails on crashes, panics, assertions, and sanitizer findings.
- Seed the corpus with valid examples and add a dictionary for format keywords when the parser has them.
- Bound input size, time, and memory so a bad input cannot hang or exhaust the runner.
- Use sanitizers where the language supports them (ASan, UBSan, MSan); a crash without a sanitizer may be a silent memory error.
- Reproduce, minimize, and convert every crash into a regression test before fixing it.

## Triage and CI

- Triage flaky crashes, timeouts, and out-of-memory findings separately; OSS-Fuzz data shows these are common and noisy.
- Run bounded fuzz sessions in CI for touched targets; put longer campaigns on a schedule or dedicated runner for critical surfaces.
- Keep corpus and seeds in the repository or a stable artifact store so coverage accumulates across runs.
- Do not run untrusted code outside the project's sandbox or normal runner permissions; see `security` for isolation rules.

## Next in the chain

- Crash or counterexample found? `debugging` for the root cause, then `writing-tests` for the regression test.
- Tests added or edited? Scan with `rotten-tests` and prove with `mutation-checks` where practical.
- Parser or protocol exposed to untrusted input? `security` and `vulnerability-audit` apply.
- Bounded resource use? `efficiency` covers input limits and queue bounds.
