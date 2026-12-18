---
name: structure
description: "Map the project's layout, call chains, and toolchain before planning or changing anything."
---

You can't judge a change you can't see the edges of. Build the map first: what's here, what talks to what, and how it gets built and verified.

## The file map

- Read the README first, before the tree: it states what the project is, how it is built and verified, and the conventions the directory listing cannot show. If it is missing, stale, or silent on the toolchain, note that as a gap instead of guessing.
- Run `tree --gitignore` at the project root (or the equivalent for the environment) so gitignored-but-present files like vendored deps, generated code, and local config don't surprise you later.
- If output overflows, keep paging until you have the whole structure. A partial map produces confidently wrong conclusions.
- Note the entry points: where execution starts, where the public API surface is, where config lives.

## Recent history

- Check the last few commits (`git log -n 5 --oneline`) before finishing the map. Recent history shows what changed, what the current work builds on, and which conventions recent changes followed.
- Read the messages, not just the tree: the subject line records intent the tree cannot show. If the task touches a specific area, narrow the check with `git log -n 5 --oneline -- <path>`.

## The dependency map (when planning a change)

- Trace call sites, call chains, and dependent code for everything in scope: who calls this, what it calls, what shares its state.
- Find the conventions: how neighboring code does the thing you're about to do (error handling, naming, module layout). Follow the existing repo conventions unless asked otherwise. Matching them is the default.
- If the existing conventions are sloppy or low-quality, follow them for the current task anyway and suggest improving the repo as a separate task, so the current change stays scoped and the baseline can improve deliberately.
- Identify the build system and toolchain: how it's compiled, how it's tested, what the one-command verification gate is if one exists.
- If no one-command verification gate exists (a single command that builds, lints, and tests everything), proposing one becomes part of the plan. The `audit` skill flags its absence as a gap; this is where the gap gets closed.

## Report

Summarize the map as orientation for whoever reads next: directory shape in brief, the relevant call graph for the task at hand, the toolchain commands that matter, and any recent commits that explain the current state. Keep it scoped to what the task needs; this is reconnaissance, not a book report.

## Next in the chain

- Change planned? Invoke `steps` with the map as input.
- Setting up a new project or baseline? Invoke `project-setup`.
- Refactoring applicable? Invoke `refactor` with the map before restructuring code or directories.
- Repo-wide compliance check requested? Invoke `audit`.
- Question answered, nothing to change? Done; no chain.
