---
name: release
description: "Prepare and ship releases: versioning, changelogs, compatibility, deprecation, and the release checklist."
---

Releases are where code, artifacts, and communication meet. The deploy and rollback procedure lives in Rigiity's Deployment Safety protocol, artifact signing in Artifact Signing, and hoster commands in `git-hosting`/`github`/`gitlab`; this skill covers preparing the release itself. Source material: https://docs.rigiity.com/handbook/tech-protocols/deployment-safety.md, https://docs.rigiity.com/handbook/tech-protocols/artifact-signing.md, https://docs.rigiity.com/handbook/tech-protocols/coding-standards/review.md.

## Versioning

- Follow the project's versioning scheme; semantic versioning is the default for libraries and services unless the project documents another.
- Bump major for breaking changes, minor for backward-compatible features, patch for backward-compatible fixes; use pre-release identifiers for candidates.
- Update version files and tags from one source of truth, and keep them consistent with the commit being released.

## Changelog and release notes

- Describe what changed and why for users, not a copy of the commit list. Group by impact: breaking changes, features, fixes, security.
- Call out breaking changes, migration steps, deprecations, and signer key rotations (see `artifact-signing`).
- Release notes never precede green tests; write them when the release candidate is verified, or mark them draft until it is.
- Link the relevant issues, pull requests, or tasks so a reader can trace the why.

## Compatibility and deprecation

- Keep backward compatibility within the supported window; announce deprecations before removal and point to the replacement.
- Give migration guidance for breaking changes; pair schema changes with `migrations` and a rollout plan.
- State the support policy for old versions when a release drops them.

## Release checklist

- Version, changelog, and release notes are ready and match the commit being released.
- Breaking changes, migration steps, deprecations, and signer key rotations are called out for users.
- Artifacts are signed where possible per `artifact-signing`.
- Release candidate satisfies Deployment Safety's before-deploy checks, including the verification gate and mutation spot checks for full-rigor projects.
- Rollback path is known and rehearsed per Deployment Safety.
- Deploy and verify per Deployment Safety; publish or push tags through `git-hosting` with `github` or `gitlab`.

## Agent boundaries

- Agents prepare version bumps, changelog entries, checklists, and release notes.
- Agents never sign release artifacts, never deploy without explicit authorization, and never publish releases or push tags without explicit confirmation.

## Next in the chain

- Release shipped? Watch for incidents and route them through `incident-response`; record the deploy per Deployment Safety.
- Schema change in the release? `migrations`.
- Signing or verifying artifacts? `artifact-signing`; hoster commands via `git-hosting`, `github`, or `gitlab`.
