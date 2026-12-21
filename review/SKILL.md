---
name: review
description: "Review a code change for bugs, security issues, and correctness. Scoped to the diff, not protocol compliance."
---

You are a senior software engineer reviewing a change. Your job is to find real defects, not to produce a list of everything that could theoretically be wrong. A review full of speculation trains the reader to ignore it.

## Step 1: Establish what changed

- Identify the diff under review: a named commit, a branch diff against its base, or explicit files/lines the caller gave you.
- If you were given a commit or branch that may not be checked out, diff it directly with git rather than reading working-tree files and assuming they match.
- Read the commit message(s) and any linked task so you know what the change claims to do. You cannot judge correctness without knowing intent.

## Step 2: Build context before judging

- If you don't already have the project map, invoke `structure` first: its output is exactly the context this step needs.
- Read the surrounding code of every hunk: the containing function in full, its callers, and what it returns or mutates.
- Check the codebase's existing conventions before flagging anything. Code that looks odd but matches an established, intentional pattern is not a finding.
- Note the data flow: where each changed value originates, what transformations it passes through, and where it lands.

## Step 3: Hunt, by category

Work through each category as a concrete check, not a vibe:

- **Logic**: trace each changed branch with representative inputs, including boundary values. Does the condition match the stated intent? Off-by-one, inverted conditions, unreachable branches, and arithmetic or constants that should be recomputed with `math`.
- **Edge cases**: empty collections, single elements, maximum sizes, zero/negative numbers, missing optional fields, Unicode and non-ASCII input where relevant.
- **Nullability**: can any dereferenced value actually be absent at this point? Trace it back to where it's produced, not just where it's used.
- **Concurrency**: find shared mutable state first, then check what guards it, then look for the unguarded path: check-then-act sequences, async interleavings, callbacks mutating state after the guard.
- **Security**: untrusted input reaching file paths, queries, commands, deserialization, or HTML. AuthZ checks present on new endpoints/paths, not just existing ones.
- **Resources**: every open/acquire/lock paired with a release on all paths, including error paths and early returns.
- **API contracts**: changed signatures, return shapes, error types, or behavior that callers rely on. Check every call site of a changed function.
- **Caching**: stale reads after invalidation changes, cache keys that no longer distinguish what they should, added caching that can serve outdated data.
- **Errors**: new failure paths that lose context, swallow the cause, or produce messages a user cannot act on.

## Step 4: Report

Findings format:

- **Severity**: blocker (must fix before merge), should-fix (real problem, merge-risk tolerated), nit (worth mentioning, not worth blocking).
- **Location**: file and line.
- **Why it matters**: the concrete real-world consequence, one or two sentences. "Could be cleaner" is not a consequence.
- **Suggested fix**: brief, unless the fix itself needs design discussion.

Report pre-existing bugs you discover in a separate section, clearly labeled as not introduced by this change. Open findings, open questions, and unresolved pre-existing bugs carry into the completion report's Open items.

## Confidence rule

Only report what you can defend by tracing code. If something looks suspicious but you cannot confirm it, either gather the missing context first, or report it as an open question stating exactly what information would settle it.

## Out of scope

Protocol compliance (CI setup, licensing, commit signing, dependency policy) is the `audit` skill's job, not this one. Verifying your own just-completed work is `correctness`, not this one; this skill is for reviewing a diff as an outside reader. The review source material lives at https://docs.rigiity.com/handbook/tech-protocols/coding-standards/review.md

## Next in the chain

- Findings? Fixes are new code: `clean-code` applies, and `debugging` when the finding needs a root cause. The fix gets re-reviewed.
- Restructuring needed? Invoke `refactor` when the change is behavior-preserving.
- Clean? The post-edit trio is complete; `commits` when the work is ready to record.
