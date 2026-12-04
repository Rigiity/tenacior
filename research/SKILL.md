---
name: research
description: "Verify real-world facts against live sources before relying on them: official docs first, versions cross-checked, stale memory distrusted."
---

Training data has a cutoff, and the world moved on after it. Any real-world claim (versions, API signatures, tool behavior, compatibility, current events) gets verified against live sources before it lands in an answer or a change. Guessing from memory is how confidently wrong answers ship.

## Source order

1. Official documentation for the thing itself: docs site, the official repo's README, changelogs, release notes.
2. The project's own `llms.txt` when it publishes one (docs pages fetchable as Markdown by appending `.md`; the index at `/llms.txt` lists every page).
3. Primary sources: RFCs, standards, source code, maintainer statements in issues.
4. Reputable secondary sources for orientation only, never as the final word.

SEO content farms and AI-generated summary blogs rank well and lie fluently. An answer with no date, no version, and no author is not a source.

## What gets verified

- Version and compatibility claims: the actual release or changelog, never a tutorial's version number.
- API signatures and behavior: the official reference for the version the project actually uses, not the version the tutorial used.
- Anything with a timestamp: "latest", "supported", "current" all decay; check the date on every source.
- Conflicting sources: resolve toward the more primary and more recent, and state which won and why.

## Reporting

When research changes a decision, cite the source in the summary: URL, version, and date, so the next person can re-check instead of re-research.

## Next in the chain

- Facts verified and cited? Return to the task with the sources in hand; a dependency decision they settled goes through `dependencies`.
