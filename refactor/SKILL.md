---
name: refactor
description: "Restructure code or directory layout without changing behavior. Use when refactoring, moving files, or reorganizing modules, with byte-identical behavior checks after every edit."
---

Refactoring changes structure without changing behavior. If behavior changes, that is a feature, fix, or redesign, not a refactor. The target is byte-identical observable behavior: same output, same errors, same exit codes, same generated files, same side effects.

## Before touching code

- Map the project with `structure` first, including the current directory hierarchy, module boundaries, and conventions. Follow the repo's existing conventions unless asked otherwise.
- Establish a behavior baseline before editing: run the tests and capture the outputs that matter (stdout, stderr, exit codes, generated artifacts, serialized data, API responses). If coverage is missing, add characterization tests with `writing-tests` before moving code; a refactor without a baseline cannot prove behavior is unchanged.
- Plan with `steps` when the change is more than trivial: list the moves, renames, and structural edits, and the behavior checks that will prove each step.
- Keep the refactor scoped to structure. Do not mix in bug fixes, features, or behavior changes; do those separately.

## Refactoring best practices

- Make small, reviewable steps: one rename, extraction, move, or hierarchy change at a time. Run the behavior check after each step, not just at the end.
- Preserve public contracts: names, signatures, return shapes, error types, file paths that callers rely on, configuration keys, and serialized formats. If a contract must change, stop; that is an API change, not a refactor, and needs the user's approval.
- Improve structure toward clear responsibilities: extract functions and types when a unit does too much, flatten deep nesting, remove duplication at the third copy, delete dead code, and give names that carry meaning. Follow `clean-code` for language idiom.
- Move code with history where possible (`git mv`) so blame and history survive.
- Keep the diff honest: no drive-by rewrites, no formatting churn unrelated to the refactor, no "while I'm here" changes.
- Update every reference when moving or renaming: imports, exports, call sites, build files, package manifests, configuration, docs, tests, and scripts. The build and the full test suite must pass.
- Do not change behavior to make a refactor easier. If the structure cannot be improved without a behavior change, stop and surface the tradeoff.

## Directory structure hierarchy

- Start from the current map (`structure`) and the repo's existing conventions; match the established layout before inventing a new one.
- Organize by responsibility and domain, not by file type or incidental history. Group code that changes together and keep boundaries clear.
- Keep the hierarchy shallow enough to navigate and deep enough to show ownership: avoid both dumping everything at the root and nesting directories that contain a single file for no reason.
- Place public entry points, configuration, shared code, and tests where the project already expects them. Keep tests mirroring the source layout.
- Avoid circular dependencies and reaching into another module's internals; move shared pieces to a neutral location instead of importing across layers.
- Prefer clear, consistent directory and file names. Follow the language and repo naming conventions.
- Move files as their own steps, update imports and build config in the same step, and run the behavior check immediately after each move.

## Behavior-identity check

After every file edit and again at the end of the refactor, scan the diff for byte-identical behavior and fix anything that is not identical:

- Compare current outputs against the baseline captured before the edit, byte for byte: stdout, stderr, exit codes, generated files, serialized output, and API responses (`cmp`, `diff`, checksums, or the project's golden tests). "Looks the same" is not enough.
- Run the full test suite and any golden or characterization tests. A test that was not run is not evidence.
- Re-check each changed call site and public contract: same names, signatures, defaults, error messages, ordering, and side effects.
- If any byte differs, fix the refactor until the behavior matches, or stop and get the user's approval to treat the difference as an intentional behavior change outside the refactor.
- Run `behavior` and `correctness` on the diff and report the result. The behavior report for a refactor should say no behavior change.

Related: `structure` for the map, `steps` for the plan, `clean-code` for style, `writing-tests` for characterization tests, and `review`, `correctness`, and `behavior` for the post-edit checks.

## Next in the chain

- Behavior-identical? Run `review`, `correctness`, and `behavior` on the diff, then `commits` with the refactor kept separate from behavior changes.
- Behavior changed? Stop: that is a feature or fix, so invoke `steps` for the behavior change instead of calling it a refactor.
- Need characterization tests first? `writing-tests`, then `rotten-tests` and `mutation-checks`.
