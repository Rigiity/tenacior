---
name: clean-code
description: "Write code that reads well across languages: general guidelines that travel between languages, plus the idiomatic conventions of the language actually in use."
---

Clean code is what makes a codebase hold up for years: the next reader, often us months later, has to understand it, change it, and trust it. The AGENTS.md rules carry the always-on kernel; this skill carries the fuller discipline in two layers: guidelines that travel across languages sharing constructs, and the idioms of the language actually in use. Source material: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/writing-code.md

## Guidelines that travel

- Names carry meaning: a name says what a thing is or does, in the domain's vocabulary. Abbreviations only when the domain owns them.
- Functions and types do one job at the size the job needs; deep nesting gets flattened with early returns or extraction when it hurts readability.
- Duplication is debt: the third copy of a block is the one that gets refactored, not the first, and not never.
- Dead code goes: commented-out blocks, unreachable branches, and unused imports get deleted rather than kept "just in case". History lives in git.
- Comments explain why: the code already says what it does, so a comment earns its line by recording a decision, a constraint, or a workaround the code cannot show.
- Errors are handled where it makes sense, with messages per the `error-ux` skill; a silently swallowed failure is a defect.
- Separation of concerns and SOLID guide structure: each unit owns one responsibility and depends on abstractions where change is expected.
- Consistency with the surrounding code outranks personal preference: a codebase with one style beats a codebase with several good ones.

## The language in use

- Follow the language's idiomatic conventions: naming case, error style, module layout, formatting. Idiom is what makes code feel native rather than like a transpiled accent.
- Constructs shared across languages (loops, classes, closures, generics) still idiom differently per language; translate the concept, not the syntax.
- When unsure of a language's conventions, research them per the `research` skill: official style guides and the standard library's own code are the authorities.
- Tooling enforces what memory cannot: run the project's formatter and linters, and if the project has none, proposing one follows the `structure` skill's verification-gate rule.

Related: `review` for catching what slipped through, `research` for looking up a language's conventions, `error-ux` for the messages errors carry, `refactor` for behavior-preserving restructuring, `efficiency` for keeping resource use lean while writing, and `structure` for map-first changes.

## Next in the chain

- Code written? The post-edit checks follow: `review`, `correctness`, and `behavior` on the change.
- Refactoring existing code or directory layout? Invoke `refactor` for the behavior-preserving workflow.
