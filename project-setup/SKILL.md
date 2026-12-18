---
name: project-setup
description: "Bootstrap a new project or bring an existing repository up to the Tenacior baseline: decisions, repo layout, verification gate, agent context, security, dependencies, and releases."
---

Project setup establishes the baseline a project needs before the real work starts. It turns a project idea into a repository that is buildable, testable, documented, and ready for agents, without over-building for a project that does not need it. Source material: https://docs.rigiity.com/handbook/tech-protocols/repo-audits.md and https://docs.rigiity.com/handbook/tech-protocols/coding-standards/overview.md

## Two paths

- **New project:** settle the project brief, choose the baseline, create the repository, and verify it. Use this skill from the start.
- **Existing project:** map it with `structure` first, read the README and conventions, and run `audit` for gaps. Fill only the applicable gaps, preserve working conventions, and propose larger changes as separate tasks. Use `refactor` when the directory layout itself needs restructuring.

## Step 1: Settle the brief

Ask the user; do not invent project facts or make unilateral choices:

- What problem it solves, who it is for, what is in scope, and what is explicitly out.
- What the first release looks like and what "done" means for it.
- Criticality: full-rigor or lightweight. Scale the rest of the setup to it.
- Owner and maintenance story: who maintains it after release and the expected ongoing load.
- Stack, package manager, and supported platforms. State which platform is primary and which are best-effort.
- License and why; check the licenses of the planned dependency surface for compatibility (see `licensing`).
- Project name: check it is usable on the platforms, registries, and domains the project will use.
- Hosting and CI provider, whether it releases artifacts or deploys a service, and who signs releases.

Non-software projects (documentation, assets, data) skip the software-specific baseline unless they opt in; signing, licensing, and provenance still apply. Record the decisions in the README or a project brief so the next person can see why the setup looks the way it does. Agree the decisions and the baseline plan with `steps` before creating or editing files.

## Step 2: Create the repository baseline

- **README:** what the project is, how to build, run, and test it, its criticality classification, supported platforms, and where the docs live.
- **Project `AGENTS.md`:** project-specific instructions for coding agents: build/test/run commands, architecture and entry points, conventions, gotchas, and a pointer to the globally installed Tenacior protocol. Do not copy the protocol core into the repo; the installer owns it, and per-agent copies are not needed.
- Keep secrets, machine-specific paths, and org or personal profile facts out of the tracked `AGENTS.md`; those belong in the global local profile.
- **License and provenance:** `LICENSE`, and `NOTICE` or third-party notices where applicable. Record the license choice in the README.
- **Repository hygiene:** `.gitignore` for build artifacts, local config, and secrets; `.gitattributes` for line endings if the project spans platforms.
- **Directory layout:** source, tests, docs, config, and scripts in the layout the language and project conventions expect. Keep it simple; do not add empty structure for hypothetical future needs.
- **Docs:** README is the entry point; add architecture, contributing, security, and changelog docs as the project's size and criticality warrant.

## Step 3: Build the verification gate

- One command that builds, lints, and tests everything. Use the stack's standard tools; do not invent a custom gate when the language has one.
- Set up the test framework and at least a smoke test. Use `writing-tests`, then scan with `rotten-tests` and `mutation-checks` when tests become substantive.
- Add a formatter and linter configuration. If the project has none and the stack has standard ones, set them up now rather than later.
- Wire the gate into CI. Keep CI minimal: least permissions, pinned actions or tool versions, and runs that add coverage. Test platforms you cannot test locally in CI; do not spend automatic runs where they add nothing.

## Step 4: Dependencies and security

- Start with the smallest dependency surface that does the job. Evaluate each dependency with `dependencies` before adding it and check its license with `licensing`; pin exact versions, commit the lockfile, and keep the audit trail.
- Follow `security`: no secrets in the repository, clear secret handling, least-privilege credentials, no custom cryptography, and a security contact or reporting policy for the project.
- Require signed commits and match the repo's commit conventions; see `commits`.
- Configure branch protection or the host's equivalent for the project's criticality: reviews and status checks on the main branch.

## Step 5: Release and deploy, only if applicable

- If the project ships artifacts, set up versioning, a changelog, and artifact signing with `artifact-signing`.
- If it deploys a service, document the deploy and rollback path, the production checks, and the incident contact; see `incident-response`.
- Skip this step when there is nothing to release or deploy, and say so in the setup report.

## Step 6: Verify and close

- Run the verification gate from a clean checkout or fresh clone.
- Run `audit` against the protocols; surface any findings that belong to the setup and fix them only as agreed.
- Run `review`, `correctness`, and `behavior` on the setup changes, and commit with `commits`.
- Report the decisions, what was created or updated, what was verified, and anything deferred with the reason. Get the user's approval for deferrals.

Related: `structure` for the map, `steps` for the plan, `dependencies` for dependency decisions, `licensing` for license checks, `security` for hardening, `writing-tests` for the test baseline, `artifact-signing` for releases, `audit` for the post-setup check, and `refactor` for restructuring an existing layout.

## Next in the chain

- New baseline in place? Run `audit` to verify compliance, then `commits`.
- Existing project with gaps? Agree the gap list with `steps`, fill them incrementally, and re-run `audit`.
- Layout needs changing? Invoke `refactor` before moving files or directories.
- Need a dependency, license check, security review, or release setup? Invoke `dependencies`, `licensing`, `security`, or `artifact-signing` as applicable.
