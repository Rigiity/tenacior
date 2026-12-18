# Tenacior Protocols

Tenacior is an open reliability workflow for coding agents, created by [Rigiity](https://rigiity.com). This repository is the source of truth for the Tenacior protocols and per-tool agent config. Pull the repo, run the installer, and your coding agent runs on the Tenacior workflow.

Using the Tenacior protocols implies no affiliation, partnership, endorsement, or responsibility by Rigiity. Rigiity is not responsible for projects, agents, or outputs that use these protocols. The name Tenacior is Latin for "more tenacious."

> **Criticality: lightweight.** Advisory agent skills, not depended-on software. Output is still reviewed and verified downstream.

## Layout

- `<skill>/SKILL.md` — one skill per directory, auto-detected by the installers.
- `devin/AGENTS.md` — the org-neutral Tenacior protocol config for Devin.
- `devin/AGENTS.local.md` — your local profile and personal rules; gitignored, copied to the agent config automatically when present.
- `devin/AGENTS.local.example.md` — template for the local profile.
- `install.sh` / `install.bat` — cross-platform installers (bash for Linux/macOS, batch for Windows).

Support for other agents' rules and skills directories comes as-needed; Devin is the first.

## Local profile

The public core in `devin/AGENTS.md` stays org-neutral. Put the facts that are specific to your organization or project in `devin/AGENTS.local.md`:

1. Copy `devin/AGENTS.local.example.md` to `devin/AGENTS.local.md`.
2. Fill in the organization profile (name, mission, website, source material, designated release signers, key custody, commit signing method, supported systems, units preference, license policy) and any personal rules.
3. Run the installer.

The installer copies `devin/AGENTS.local.md` when it exists. When it does not, an existing local profile at the target is left untouched.

## Staying up to date

1. `git pull` this repo.
2. Run `./install.sh` (or `install.bat` on Windows).

The installer copies `devin/AGENTS.md` into the agent's global config (`~/.config/devin/` or `%APPDATA%\devin\`), copies `devin/AGENTS.local.md` when present, and mirrors every skill into the agent's skills directory. Skills removed from the repo get pruned from the target; skills you installed yourself are never touched. A target directory can be passed as the first argument for testing or non-default setups.

## Keeping agent attention

At the start of a task, it helps to end the prompt with `Follow protocol strictly.` rather than trusting the agent to reach for `AGENTS.md` and the protocol on its own. The effect depends on the model, but it costs one sentence and keeps attention on the workflow.

Long sessions and large edits make it easy for an agent to skim its own work. When that happens, paste this into the agent's chat as an interrupt:

```text
Review that edit carefully; trace logic; find faulty logic; look for edge cases; enumerate many possibilities; especially if math-heavy; fix any findings (including nits), then continue as you normally would
```

This is a manual check, not a skill, and that is deliberate. A skill only runs when the agent decides to invoke it; a pasted interrupt puts the review in front of the model at the moment it matters. Use it after a large edit, after a long stretch without a review, or when the change is math-heavy or edge-case-heavy.

## Conventions

- One `SKILL.md` per skill directory, with quoted `name` and `description` frontmatter (colons break unquoted values). The installers auto-detect skills; no registry update needed for them.
- `tenacior/SKILL.md` is the pack's root index: every skill gets a row in its table.
- Skills end with a `## Next in the chain` section naming the skills to invoke next given what just happened; the situational list in `devin/AGENTS.md` stays the canonical index.
- Commits: signed, conventional prefixes (`feat:`, `fix:`, `chore:`), one imperative subject line, no body.
- Line endings are pinned in `.gitattributes`: `*.sh` stays LF, `*.bat` gets CRLF.

### Adding a skill

1. Create `<skill>/SKILL.md` with quoted frontmatter.
2. Add a row to the index table in `tenacior/SKILL.md`.
3. If the skill has a situational trigger, add a matching bullet to the "Situational invocations" list in `devin/AGENTS.md`.
4. Link the source material on docs.rigiity.com when a corresponding page exists (some skills are independent and have none), and cross-reference related skills.
5. Run the installer to sync.

## Source material

The Rigiity handbook at [docs.rigiity.com](https://docs.rigiity.com) is the public source material behind these protocols. It is written for Rigiity's teams; read it as the standard behind the skills. Not every skill has a corresponding handbook page; some are independent, self-contained practices. These skills complement the handbook; they don't replace it.

## Attribution and license

Tenacior protocols, created by [Rigiity](https://rigiity.com). Using them implies no affiliation, partnership, endorsement, or responsibility by Rigiity.

- Protocol text and skills: Creative Commons Attribution 4.0 International (CC BY 4.0). See `LICENSE`.
- Installer scripts: MIT License. See `LICENSE-CODE`.
- See `NOTICE` for attribution details.

The Rigiity handbook at docs.rigiity.com is Rigiity's documentation and carries its own license.
