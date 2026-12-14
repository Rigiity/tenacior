# Rigiity Agent Skills

The source of truth for Rigiity's agent skills and per-tool agent config, maintained by [Rigiity](https://rigiity.com). Pull the repo, run the installer, and your coding agent runs on the org's principles and context.

> **Criticality: lightweight.** Advisory agent skills, not depended-on software. Output is still reviewed and verified downstream.

## Layout

- `<skill>/SKILL.md` — one skill per directory, auto-detected by the installers.
- `devin/AGENTS.md` — the org's always-on agent config for Devin.
- `devin/AGENTS.local.md` — personal rules; never committed, copied to the agent config automatically when present.
- `install.sh` / `install.bat` — cross-platform installers (bash for Linux/macOS, batch for Windows).

Support for other agents' rules and skills directories comes as-needed; Devin is the first.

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
- `rigiity/SKILL.md` is the pack's root index: every skill gets a row in its table.
- Skills end with a `## Next in the chain` section naming the skills to invoke next given what just happened; the situational list in `devin/AGENTS.md` stays the canonical index.
- Commits: SSH-signed, conventional prefixes (`feat:`, `fix:`, `chore:`), one imperative subject line, no body.
- Line endings are pinned in `.gitattributes`: `*.sh` stays LF, `*.bat` gets CRLF.

### Adding a skill

1. Create `<skill>/SKILL.md` with quoted frontmatter.
2. Add a row to the index table in `rigiity/SKILL.md`.
3. If the skill has a situational trigger, add a matching bullet to the "Situational invocations" list in `devin/AGENTS.md`.
4. Link the canonical handbook page on docs.rigiity.com when one exists, and cross-reference related skills.
5. Run the installer to sync.

## Related

Our public protocols (coding standards, testing, review, security) live at [docs.rigiity.com](https://docs.rigiity.com). These skills complement them; they don't replace them.
