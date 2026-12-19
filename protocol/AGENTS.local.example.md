# Local profile and personal rules

Copy this file to `protocol/AGENTS.local.md` in your clone of the repository and fill in what applies to your organization or project. The installer includes it in the selected agent's config when present; when it is absent, an existing local profile at the target is left untouched. For Claude Code, the installed `CLAUDE.md` imports this file alongside `AGENTS.md`. For Pi, it is written to `APPEND_SYSTEM.md`. For Hermes, it is written to a marked block in `SOUL.md`. For OpenCode, it is written to a marked block in `AGENTS.md`. For Codex, it is written to a marked block in `AGENTS.md`. For Gemini CLI, it is written to a marked block in `GEMINI.md`. The copied `protocol/AGENTS.local.md` is gitignored and never committed; this example file stays tracked so the template is always available.

The Tenacior protocols in `AGENTS.md` stay org-neutral; this file holds the facts that are specific to your organization or project.

## Organization profile

- Organization name:
- Mission:
- Website:
- Documentation or source material:
- Designated release signers:
- Release signing key custody:
- Commit signing method:
- Supported systems and OS mix:
- Units preference:
- License policy:

## Personal rules

- Add any personal preferences or context here.
