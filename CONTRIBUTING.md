# Contributing to Tenacior

Contributions are welcome: skill proposals, installer fixes, documentation corrections, and bug reports. See the [README](README.md) for installation, usage, and the protocol overview.

## Layout

- `<skill>/SKILL.md` — one skill per directory, auto-detected by the installers.
- `protocol/AGENTS.md` — the org-neutral Tenacior protocol config shared by every agent.
- `protocol/AGENTS.local.md` — your local profile and personal rules; gitignored, included in the selected agent's config automatically when present.
- `protocol/AGENTS.local.example.md` — template for the local profile.
- `install.sh` / `install.bat` — cross-platform installers (bash for Linux/macOS, batch for Windows), with per-agent options.
- `install-blocks.ps1` — Windows PowerShell helper for the Hermes `SOUL.md`, OpenCode and Codex `AGENTS.md`, and Gemini CLI `GEMINI.md` blocks.
- `tests/` — installer tests for bash and PowerShell.

Supported agents: Devin, Claude Code, Pi, Hermes, OpenCode, Codex CLI, and Gemini CLI. Adding another agent is an installer adapter, not a separate copy of the protocols.

## Testing

Installer tests run locally on Linux/macOS and in CI on Windows:

- Linux/macOS: `./tests/run.sh`
- Windows: `pwsh -NoProfile -File tests/install-windows.ps1`

The `windows-tests` GitHub Actions workflow runs the Windows tests on `windows-latest`. Linux tests run locally.

## Conventions

- One `SKILL.md` per skill directory, with quoted `name` and `description` frontmatter (colons break unquoted values). The installers auto-detect skills; no registry update needed for them.
- `tenacior/SKILL.md` is the pack's root index: every skill gets a row in its table, including its situational trigger. That table is the canonical situational index.
- Skills end with a `## Next in the chain` section naming the skills to invoke next given what just happened.
- Commits: signed, conventional prefixes (`feat:`, `fix:`, `chore:`), one imperative subject line; body or trailers only when required (sign-offs, issue references, commit templates), never by agent preference.
- Line endings are pinned in `.gitattributes`: `*.sh` stays LF, `*.bat` gets CRLF.

## Adding a skill

1. Create `<skill>/SKILL.md` with quoted frontmatter.
2. Add a row to the index table in `tenacior/SKILL.md`, including the skill's situational trigger.
3. Link the source material on docs.rigiity.com when a corresponding page exists (some skills are independent and have none), and cross-reference related skills.
4. Run the installer for the agent(s) you use to sync.
