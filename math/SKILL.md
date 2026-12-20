---
name: math
description: "Run any calculation that needs precision through code or an evaluator, never mental arithmetic: exact types for exact values, explicit units and rounding, and reproducible results."
---

Models are fluent at arithmetic and unreliable at it. Mental math and numbers written from memory produce rounding errors, off-by-digits results, unit mix-ups, and values that drift between the calculation and the answer. When a calculation needs to be right, execute it.

## When this applies

- Any calculation where precision matters: money, measurements and unit conversions, percentages, statistics, dates and times, geometry, capacities, counts, formulas, tolerances, and benchmarks.
- Any number that lands in code, config, docs, tests, a plan, or an answer, including constants, expected values, thresholds, and limits.
- Multi-step calculations, even when each step looks trivial.
- Decide the precision requirement before computing: integers, counts, currency, bit widths, and rational ratios need exact representations, while rough estimates and order-of-magnitude checks can use approximation.

## The rule

- Never do precision-requiring arithmetic in your head. Execute code or use an evaluator: a short snippet in an available runtime (Python, the project's language, a calculator or REPL, `bc`, `awk`, or the project's own expression evaluator).
- Check which runtime is available before assuming one, and prefer the project's own language or tools when they fit.
- Run the actual expression rather than retyping a result from memory, and keep the expression and output together so the number is reproducible.
- A calculation with several steps is one script, not several mental hops. Compute intermediate values in code and pass them forward.

## Exact precision

- When the value must be exact, use an exact representation: decimal types for decimal values (money, measurements, displayed percentages), rational or fraction types for ratios, integers for counts and bit widths, and arbitrary-precision integers where the range exceeds native integer width.
- Keep this language-agnostic: use whatever exact type the language or project provides. Examples include Python's `decimal.Decimal` or `fractions.Fraction`, Java's `BigDecimal`, C#'s `decimal`, and integer-scaled representations where no decimal type exists. When none is available, scaled integers or a vetted arbitrary-precision facility beat binary floats.
- Construct decimal values from strings or exact integers, never from binary floating-point values; converting a float into a decimal carries the float's representation error with it.
- Keep guard digits through intermediate steps and round only at the final step, using the rounding mode the domain requires (half-even where the standard calls for it, half-up where specified, truncation only when intended).
- Use the exact type through the whole calculation. Mixing exact types with binary floats silently reintroduces the error.

## Floating point

- Binary floating point cannot represent most decimal fractions exactly (`0.1` is not exact), so sums, comparisons, and repeated operations accumulate error.
- Do not compare floats for exact equality unless the domain guarantees it. Use a tolerance chosen from the domain, and state the tolerance when it matters.
- Watch for catastrophic cancellation, order-dependent summation, overflow, and underflow in extreme ranges. Reorder or use a more stable formulation when the numbers are far apart in magnitude.

## Verify the result

- Sanity-check the order of magnitude independently of the exact calculation.
- Recompute by an inverse operation or a second method when the stakes are high (for example, multiply back after dividing, or cross-check an exact fraction against a decimal approximation).
- Check units explicitly and convert with stated factors; dimensional analysis catches many wrong formulas before the number is used. Do not mix units or prefixes (seconds vs milliseconds, bytes vs bits, percent vs fraction, Imperial vs Metric).
- Check signs, zero, negative values, inclusive and exclusive boundaries, and division by zero.
- When a computed value lands in code, config, docs, or tests, assert it with a test or a verification command so the number is checked again later.

## Estimates

- Rough estimates and order-of-magnitude checks may be mental, but label them as estimates and never promote an estimate to a precise value without computing it.
- A number that needs to be right gets computed, even when the mental result looks obvious.

## Failure modes to avoid

- Mental arithmetic presented as fact, with confident digits and no computation.
- Silent precision loss from binary floats in money, measurements, or decimal percentages.
- Double rounding: rounding intermediate steps and then rounding again.
- Unit mix-ups and missing conversion factors.
- Off-by-one errors in counts, ranges, and inclusive or exclusive boundaries.
- Reusing a number from earlier in the session without re-verifying it.

Related: `correctness` for verifying the finished result, `review` for catching arithmetic in a diff, `writing-tests` for asserting computed values, `debugging` for tracking down a numeric bug, `steps` for flagging math-heavy plans, and `probing` for throwaway calculation scripts.

## Next in the chain

- Computed value lands in code or tests? `writing-tests` turns it into a checked assertion, then `review`, `correctness`, and `behavior` verify the change.
- A calculation exposed a wrong value in existing code or docs? `debugging` finds the root cause, then the fix follows `clean-code`.
- Need to verify the final answer? `correctness` confirms the bar holds before closing out.
