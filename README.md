# Tenacior Protocols

Tenacior is an open reliability workflow for coding agents, created by [Rigiity](https://rigiity.com). This repository is the source of truth for the Tenacior protocols and per-tool agent config. Pull the repo, run the installer, and your coding agent runs on the Tenacior workflow.

Using the Tenacior protocols implies no affiliation, partnership, endorsement, or responsibility by Rigiity. Rigiity is not responsible for projects, agents, or outputs that use these protocols. The name Tenacior is Latin for "more tenacious."

> **Criticality: lightweight.** Advisory agent skills, not depended-on software. Output is still reviewed and verified downstream.

## Why it exists

Tenacior started as Rigiity's own agent instructions. We needed a good workflow that was standardized across our projects, so we wrote it down and kept refining it. Over time it grew from those instructions into this full pack of skills and installers.

We have used it extensively on Rigiity's internal and external projects, and it has improved quality compared to working without it.

Tenacior is intentionally heavier than a default agent setup. It asks for more planning, more review passes, and more context, and it trades tokens and time for quality. If token efficiency is your priority, this is not the right tool.

## Layout

- `<skill>/SKILL.md` — one skill per directory, auto-detected by the installers.
- `protocol/AGENTS.md` — the org-neutral Tenacior protocol config shared by every agent.
- `protocol/AGENTS.local.md` — your local profile and personal rules; gitignored, copied to the selected agent's config automatically when present.
- `protocol/AGENTS.local.example.md` — template for the local profile.
- `install.sh` / `install.bat` — cross-platform installers (bash for Linux/macOS, batch for Windows), with per-agent options.
- `tests/` — installer tests for bash and PowerShell.

Supported agents: Devin, Claude Code, and Pi. Adding another agent is an installer adapter, not a separate copy of the protocols.

## Agents

The installers take an agent name and an optional target root:

```text
./install.sh devin
./install.sh claude
./install.sh pi
```

- **Devin:** reads `AGENTS.md` and `AGENTS.local.md` directly from `~/.config/devin/` (`%APPDATA%\devin\` on Windows) and global skills from `~/.config/devin/skills/`.
- **Claude Code:** reads user instructions from `~/.claude/CLAUDE.md` (or `$CLAUDE_CONFIG_DIR/CLAUDE.md`). The installer keeps the shared `AGENTS.md` and `AGENTS.local.md` in that directory and manages this block in `CLAUDE.md`:

```text
<!-- tenacior:start -->
@AGENTS.md
@AGENTS.local.md
<!-- tenacior:end -->
```

Imports work anywhere in `CLAUDE.md`, so the block is appended when the file already exists and existing content is kept. Global skills go in `~/.claude/skills/`.

- **Pi:** reads `AGENTS.md` from `~/.pi/agent/` (`%USERPROFILE%\.pi\agent\` on Windows) or `$PI_CODING_AGENT_DIR`, and global skills from `~/.pi/agent/skills/`. The installer writes the shared `AGENTS.md` and puts the local profile in `APPEND_SYSTEM.md`, since Pi does not read `AGENTS.local.md` natively. If `APPEND_SYSTEM.md` already exists without the installer's managed header, it is left untouched with a warning. If `AGENTS.override.md` exists in the agent directory, Pi uses it instead of `AGENTS.md`, and the installer warns. A trusted project `.pi/APPEND_SYSTEM.md` takes precedence over the agent-directory file.

`claude` and `claude-code` are both accepted for Claude Code, and `pi` for Pi. A target root can be passed as the second argument for testing or non-default setups.

## Local profile

The public core in `protocol/AGENTS.md` stays org-neutral. Put the facts that are specific to your organization or project in `protocol/AGENTS.local.md`:

1. Copy `protocol/AGENTS.local.example.md` to `protocol/AGENTS.local.md`.
2. Fill in the organization profile (name, mission, website, source material, designated release signers, key custody, commit signing method, supported systems, units preference, license policy) and any personal rules.
3. Run the installer for your agent (`./install.sh devin`, `./install.sh claude`, or `./install.sh pi`).

The installer copies `protocol/AGENTS.local.md` when it exists. When it does not, an existing local profile at the target is left untouched. For Claude Code, the `CLAUDE.md` block imports `AGENTS.local.md`; if the file is absent, the missing import is ignored. For Pi, the local profile is written to `APPEND_SYSTEM.md` with a managed header; an existing user-authored `APPEND_SYSTEM.md` is left untouched with a warning.

## Staying up to date

1. `git pull` this repo.
2. Run the installer for your agent: `./install.sh devin`, `./install.sh claude`, or `./install.sh pi` (or `install.bat devin` / `install.bat claude` / `install.bat pi` on Windows).

The installer copies `protocol/AGENTS.md` into the agent's global config (`~/.config/devin/` for Devin, `~/.claude/` or `$CLAUDE_CONFIG_DIR` for Claude Code, `~/.pi/agent/` or `$PI_CODING_AGENT_DIR` for Pi), copies `protocol/AGENTS.local.md` when present (for Pi, writes it to `APPEND_SYSTEM.md`), and mirrors every skill into the agent's skills directory. For Claude Code it also manages the `CLAUDE.md` import block. Skills removed from the repo get pruned from the target; skills you installed yourself are never touched. A target directory can be passed as the second argument for testing or non-default setups.

## Testing

Installer tests run locally on Linux/macOS and in CI on Windows:

- Linux/macOS: `./tests/run.sh`
- Windows: `pwsh -NoProfile -File tests/install-windows.ps1`

The `windows-tests` GitHub Actions workflow runs the Windows tests on `windows-latest`. Linux tests run locally.

## Keeping agent attention

Tenacior is designed to be attended rather than used as an autonomous driver: its performance depends on prompt interrupts and the user's intuition.

At the start of a task, it helps to end the prompt with `Follow protocol strictly.` rather than trusting the agent to reach for `AGENTS.md` and the protocol on its own. The effect depends on the model, but it costs one sentence and keeps attention on the workflow.

Long sessions and large edits make it easy for an agent to skim its own work. When that happens, paste this into the agent's chat as an interrupt:

```text
Review that edit carefully; trace logic; find faulty logic; look for edge cases; enumerate many possibilities; especially if math-heavy; fix any findings (including nits), then continue as you normally would
```

This is a manual check, not a skill, and that is deliberate. A skill only runs when the agent decides to invoke it; a pasted interrupt puts the review in front of the model at the moment it matters. Use it after a large edit, after a long stretch without a review, or when the change is math-heavy or edge-case-heavy.

## Conventions

- One `SKILL.md` per skill directory, with quoted `name` and `description` frontmatter (colons break unquoted values). The installers auto-detect skills; no registry update needed for them.
- `tenacior/SKILL.md` is the pack's root index: every skill gets a row in its table.
- Skills end with a `## Next in the chain` section naming the skills to invoke next given what just happened; the situational list in `protocol/AGENTS.md` stays the canonical index.
- Commits: signed, conventional prefixes (`feat:`, `fix:`, `chore:`), one imperative subject line, no body.
- Line endings are pinned in `.gitattributes`: `*.sh` stays LF, `*.bat` gets CRLF.

### Adding a skill

1. Create `<skill>/SKILL.md` with quoted frontmatter.
2. Add a row to the index table in `tenacior/SKILL.md`.
3. If the skill has a situational trigger, add a matching bullet to the "Situational invocations" list in `protocol/AGENTS.md`.
4. Link the source material on docs.rigiity.com when a corresponding page exists (some skills are independent and have none), and cross-reference related skills.
5. Run the installer for the agent(s) you use to sync.

## Source material

The Rigiity handbook at [docs.rigiity.com](https://docs.rigiity.com) is the public source material behind these protocols. It is written for Rigiity's teams; read it as the standard behind the skills. Not every skill has a corresponding handbook page; some are independent, self-contained practices. These skills complement the handbook; they don't replace it.

## Attribution and license

Tenacior protocols, created by [Rigiity](https://rigiity.com). Using them implies no affiliation, partnership, endorsement, or responsibility by Rigiity.

- Protocol text and skills: Creative Commons Attribution 4.0 International (CC BY 4.0). See `LICENSE`.
- Installer scripts: MIT License. See `LICENSE-CODE`.
- See `NOTICE` for attribution details.

The Rigiity handbook at docs.rigiity.com is Rigiity's documentation and carries its own license.
