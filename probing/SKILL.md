---
name: probing
description: "Run throwaway experiments and one-off utilities without polluting the repo: temp locations, real-state safety, cleanup, and promotion only when code earns a permanent home."
---

Throwaway code has one job: answer a question or do a task once. Its failure modes are quiet and cumulative: probe scripts littering the repo, getting committed by accident, touching real state, or surviving as unmaintained cruft nobody remembers. This skill covers any code not meant to live in the repository permanently.

## Probes

- A probe answers a question: does this API behave as documented, why does this parse fail, what does this data actually look like.
- Probes live in a temporary directory (such as /tmp or the OS equivalent), never in the repository or the working tree, where they can be committed by accident.
- Probes never touch real state: no production data, no real databases, no mutating calls against live systems. Use fixtures, copies, or dry modes.
- Pick probe names that cannot collide with real modules; a probe shadowing a real module poisons imports.

## Temporary utilities

- A temporary utility does a job once: a data fixup, a migration helper, a log parser, a one-off codegen run.
- Same location rules as probes: temporary directory first. The repository only if the job genuinely needs repo context, and then clearly named and removed after.
- A utility that touches real data gets the full correctness bar before it runs: dry-run first, verify the result after, and keep a way back. Temporary in lifetime, permanent in consequence.
- Skip the error-handling polish a permanent tool needs, but never swallow failures: a script that fails halfway through a data fixup must stop and say so, not continue on broken data.

## Cleanup and promotion

- Clean up when done: delete the probe or utility, or state in the summary that it remains and where, so nothing lingers silently.
- Promote to a permanent tool only when the need recurs: code used all the time earns a real home with tests and error handling per the org's standards. One-off needs get one-off code, not a new permanent utility.
- Promotion is a decision, stated in the summary; a file that quietly stayed is just leftover cruft.

Related: `debugging` for the root-cause work probes often support, `correctness` for the bar utilities touching real data must meet, `commits` for keeping throwaway files out of history.

## Next in the chain

- Question answered? Clean up, or state what remains and where.
- Promoting? The permanent version earns the full bar: `clean-code` for the implementation, `writing-tests` for the tests, then the post-edit checks.
