# Tenacior Protocols

Tenacior is an open reliability workflow for coding agents, created by [Rigiity](https://rigiity.com). This repository is the source of truth for the Tenacior protocols and per-tool agent config. Pull the repo, run the installer, and your coding agent runs on the Tenacior workflow.

Using the Tenacior protocols implies no affiliation, partnership, endorsement, or responsibility by Rigiity. Rigiity is not responsible for projects, agents, or outputs that use these protocols. The name Tenacior is Latin for "more tenacious."

> **Criticality: lightweight.** Advisory agent skills, not depended-on software. Output is still reviewed and verified downstream.

## Table of contents

- [Why it exists](#why-it-exists)
- [Is this for you?](#is-this-for-you)
- [How it works](#how-it-works)
- [Quick start](#quick-start)
- [Agents](#agents)
  - [Devin](#devin)
  - [Claude Code](#claude-code)
  - [Pi](#pi)
  - [Hermes](#hermes)
  - [OpenCode](#opencode)
  - [Codex CLI](#codex-cli)
  - [Gemini CLI](#gemini-cli)
  - [Other agents](#other-agents)
- [Local profile](#local-profile)
- [Trust and removal](#trust-and-removal)
- [Staying up to date](#staying-up-to-date)
- [Keeping agent attention](#keeping-agent-attention)
  - [Hook guides](#hook-guides)
    - [Devin CLI](#devin-cli)
- [Contributing](#contributing)
- [Source material](#source-material)
- [Attribution and license](#attribution-and-license)

## Why it exists

Tenacior started as Rigiity's own agent instructions. We needed a good workflow that was standardized across our projects, so we wrote it down and kept refining it. Over time it grew from those instructions into this full pack of skills and installers.

We have used it extensively on Rigiity's internal and external projects, and it has improved quality compared to working without it.

Tenacior is intentionally heavier than a default agent setup. It asks for more planning, more review passes, and more context, and it trades tokens and time for quality. If token efficiency is your priority, this is not the right tool.

## Is this for you?

Tenacior is a good fit when:

- The project is long-lived or the cost of a bad change is high.
- You want the agent to plan before editing and verify each change.
- You stay involved: reviewing plans, interrupting when something looks off, and checking the completion report.
- You are willing to trade tokens and time for planning, review, and tests.

Tenacior is a poor fit when:

- You want an agent that runs autonomously without review.
- You are optimizing for token cost or speed per task.
- The task is a throwaway script or a one-off change.
- You need runtime enforcement or a sandbox. Tenacior is instruction text that the agent follows, and you remain responsible for reviewing its output.

## How it works

Tenacior gives the agent a fixed workflow with gates between stages. At the start of each session the agent loads the `tenacior` skill, then checks which other skills apply as work moves along. The core loop is:

1. **Map** with `structure`: read the README, map the layout and call chains, and find the toolchain and conventions before changing anything.
2. **Plan** with `steps`: write a numbered plan with a definition of done, and agree on it before code changes.
3. **Implement** with `clean-code` and `efficiency`: after every file edit, run `review`, `correctness`, and `behavior` on that change.
4. **Verify** with `writing-tests`, `rotten-tests`, and `mutation-checks`: new or edited tests must prove real behavior and catch deliberate breakage.
5. **Final diff review**: once all changes are done, run `review`, `correctness`, and `behavior` on the complete diff; `behavior` includes the final regression pass that exercises affected behavior before and after.
6. **Report**: close with a completion report covering definition of done, todo status, behavior, and correctness.

Other skills cover debugging, refactoring, project setup, licensing, dependencies, security, incidents, commits, Git hosting, artifact signing, math, and more. The always-on rules live in `protocol/AGENTS.md`, the skill index in `tenacior/SKILL.md`, and each skill in its own directory.

Plans and reports scale with the size of the change; the gates apply either way. A direct instruction from you outranks the defaults, so you can adjust the process in the moment. The workflow is carried by instructions the agent reads, so its reliability depends on the model and on your attention; use a model with a context window of 200K tokens or more so the protocol and active skills fit without truncation. See [Keeping agent attention](#keeping-agent-attention) for the interrupt practice.

## Quick start

Requires Git and either Bash (Linux, macOS) or Command Prompt (Windows). Recommended: a model with a context window of 200K tokens or more, since Tenacior loads the protocol and several skills into context and smaller windows can truncate instructions.

> **Before you install:** Tenacior is designed to replace/overwrite instructions in the agent's main `AGENTS.md` with `protocol/AGENTS.md`. For Devin, Claude Code, and Pi, the installer replaces that file, and rerunning it overwrites it again. Anything you want preserved belongs in `protocol/AGENTS.local.md`, which the installer delivers alongside the protocol. Hermes, OpenCode, Codex CLI, and Gemini CLI keep existing content in their host file and receive Tenacior's protocol and local profile as marked blocks.

Linux, macOS, or other Unix-like systems:

```bash
git clone https://github.com/Rigiity/tenacior
cd tenacior
./install.sh devin
```

`install.sh` is stored executable in Git, so a clone keeps it runnable. If your copy is not executable, run `bash install.sh devin` or `chmod +x install.sh` first.

Windows:

```bat
git clone https://github.com/Rigiity/tenacior
cd tenacior
install.bat devin
```

Replace `devin` with `claude`, `pi`, `hermes`, `opencode`, `codex`, or `gemini` for those agents. The installer writes to the agent's global config directory; see [Agents](#agents) for the exact paths and what gets written.

## Agents

The installers take an agent name and an optional target root:

```text
./install.sh devin
./install.sh claude
./install.sh pi
./install.sh hermes
./install.sh opencode
./install.sh codex
./install.sh gemini
```

A target root can be passed after the agent for testing or non-default setups; for Codex it overrides the Codex home directory for `AGENTS.md`, while global skills stay in `~/.agents/skills/`.

Both installers accept `--skip <skill[,skill...]>` (repeatable) to leave specific skills out of an install. For example:

```text
./install.sh devin --skip math,review
install.bat devin --skip math,review
```

Skipped skills are not installed and are left out of the manifest. If a skipped skill was previously installed by Tenacior (listed in `.tenacior-managed`), the installer removes that copy and drops it from the manifest; a user-owned skill directory with the same name is left untouched. The `tenacior` skill cannot be skipped because the protocol requires it. Skips apply to that run only; rerunning without `--skip` installs the full set again.

Each agent section below covers the paths that agent reads, what the installer writes, how the local profile is delivered, caveats, and removal steps.

### Devin

Devin reads `AGENTS.md` and `AGENTS.local.md` directly from `~/.config/devin/` (`%APPDATA%\devin\` on Windows) and global skills from `~/.config/devin/skills/`.

- **Install:** `./install.sh devin` (Windows: `install.bat devin`)
- **Writes:** `AGENTS.md`, the local profile (`AGENTS.local.md`) when present, the skill directories, and `skills/.tenacior-managed`, a manifest listing the skills Tenacior manages.
- **Local profile:** the installer copies `protocol/AGENTS.local.md` when it exists; when it does not, an existing local profile at the target is left untouched. The main `AGENTS.md` is Tenacior's file and is overwritten on every install, so put anything you want preserved in `protocol/AGENTS.local.md`.
- **Removal:** delete `AGENTS.md` from the config directory, if it exists, delete `AGENTS.local.md` if the installer wrote it, delete the skill directories listed in `skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh devin` (Windows: `install.bat devin`).

### Claude Code

Claude Code reads user instructions from `~/.claude/CLAUDE.md` (or `$CLAUDE_CONFIG_DIR/CLAUDE.md`). The installer keeps the shared `AGENTS.md` and `AGENTS.local.md` in that directory and manages this block in `CLAUDE.md`:

```text
<!-- tenacior:start -->
@AGENTS.md
@AGENTS.local.md
<!-- tenacior:end -->
```

Imports work anywhere in `CLAUDE.md`, so the block is appended when the file already exists and existing content is kept. Global skills go in `~/.claude/skills/`.

- **Aliases:** `claude`, `claude-code`
- **Install:** `./install.sh claude` (Windows: `install.bat claude`)
- **Writes:** `AGENTS.md`, the local profile (`AGENTS.local.md`) when present, the skill directories, and `skills/.tenacior-managed`, a manifest listing the skills Tenacior manages. It creates `CLAUDE.md` or appends a marked import block to it.
- **Local profile:** the installer copies `protocol/AGENTS.local.md` when it exists; when it does not, an existing local profile at the target is left untouched. The main `AGENTS.md` is Tenacior's file and is overwritten on every install (existing `CLAUDE.md` content is kept), so put anything you want preserved in `protocol/AGENTS.local.md`. The `CLAUDE.md` block imports `AGENTS.local.md`; if the file is absent, the missing import is ignored.
- **Removal:** delete `AGENTS.md` from the config directory (`~/.claude/` or `$CLAUDE_CONFIG_DIR`), if it exists, delete `AGENTS.local.md` if the installer wrote it, remove the block from `<!-- tenacior:start -->` through `<!-- tenacior:end -->` in `CLAUDE.md` (delete the file if that block was its only content), delete the skill directories listed in `skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh claude` (Windows: `install.bat claude`).

### Pi

Pi reads `AGENTS.md` from `~/.pi/agent/` (`%USERPROFILE%\.pi\agent\` on Windows) or `$PI_CODING_AGENT_DIR`, and global skills from `~/.pi/agent/skills/`. The installer writes the shared `AGENTS.md` and puts the local profile in `APPEND_SYSTEM.md`, since Pi does not read `AGENTS.local.md` natively.

- **Aliases:** `pi`
- **Install:** `./install.sh pi` (Windows: `install.bat pi`)
- **Writes:** `AGENTS.md`, the local profile in `APPEND_SYSTEM.md` when present, the skill directories, and `skills/.tenacior-managed`, a manifest listing the skills Tenacior manages.
- **Local profile:** written to `APPEND_SYSTEM.md` with a managed header; when `protocol/AGENTS.local.md` is absent, an existing local profile at the target is left untouched. The main `AGENTS.md` is Tenacior's file and is overwritten on every install, so put anything you want preserved in `protocol/AGENTS.local.md`. An existing user-authored `APPEND_SYSTEM.md` is left untouched with a warning unless it starts with the Tenacior managed header.
- **Caveats:** if `AGENTS.override.md` exists in the agent directory, Pi uses it instead of `AGENTS.md`, and the installer warns. A trusted project `.pi/APPEND_SYSTEM.md` takes precedence over the agent-directory file.
- **Removal:** delete `AGENTS.md` from the agent directory, if it exists, delete `APPEND_SYSTEM.md` only if its first line is the Tenacior managed header (otherwise remove the Tenacior content from it manually), delete the skill directories listed in `skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh pi` (Windows: `install.bat pi`).

### Hermes

Hermes reads global identity from `~/.hermes/SOUL.md` (`%LOCALAPPDATA%\hermes\SOUL.md` on Windows) or `$HERMES_HOME/SOUL.md`, and global skills from `~/.hermes/skills/` (or `$HERMES_HOME/skills/`). Hermes has no global `AGENTS.md`; the installer manages a protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and a local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) in `SOUL.md`, preserving existing content, and does not create `AGENTS.md` or `AGENTS.local.md`.

- **Install:** `./install.sh hermes` (Windows: `install.bat hermes`)
- **Writes:** the protocol and local profile blocks in `SOUL.md`, the skill directories, and `skills/.tenacior-managed`, a manifest listing the skills Tenacior manages.
- **Local profile:** written into a marked block in `SOUL.md`; when `protocol/AGENTS.local.md` is absent, an existing local profile block is left untouched. Existing `SOUL.md` content is preserved around the Tenacior blocks; the local profile block is where instructions you want kept alongside the protocol belong.
- **Caveats:**
  - If `SOUL.md` is missing or empty, the installer warns and skips the protocol; start Hermes once to seed a missing `SOUL.md`, or add identity text to an empty one, then rerun the installer.
  - Hermes truncates `SOUL.md` at `context_file_max_chars` (default floor 20,000 characters), so keep your own `SOUL.md` concise or raise that setting.
  - Hermes's skill index shows the first 60 characters of each description by default; raise `skills.index_desc_limit` in `$HERMES_HOME/config.yaml` if you want the full Tenacior descriptions.
  - Project-specific instructions still belong in project `AGENTS.md`, which Hermes reads natively.
  - Hermes profiles use their own home directory; set `HERMES_HOME` or pass the profile directory as the target root.
- **Removal:** remove the protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and the local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) from `SOUL.md`. Keep the rest of the file, and delete `SOUL.md` only if those blocks were its only content. Delete the skill directories listed in `skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh hermes` (Windows: `install.bat hermes`).

### OpenCode

OpenCode reads global instructions from `~/.config/opencode/AGENTS.md` (`$OPENCODE_CONFIG_DIR/AGENTS.md` when `OPENCODE_CONFIG_DIR` is set, otherwise `$XDG_CONFIG_HOME/opencode/AGENTS.md` when `XDG_CONFIG_HOME` is set; on Windows the default is `%USERPROFILE%\.config\opencode\AGENTS.md`, not `%APPDATA%`), and global skills from `~/.config/opencode/skills/`. OpenCode has no native `AGENTS.local.md`; the installer manages a protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and a local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) in `AGENTS.md`, preserving existing content, and does not create `AGENTS.local.md`.

- **Install:** `./install.sh opencode` (Windows: `install.bat opencode`)
- **Writes:** the protocol and local profile blocks in `AGENTS.md`, the skill directories, and `skills/.tenacior-managed`, a manifest listing the skills Tenacior manages.
- **Local profile:** written into a marked block in `AGENTS.md`; when `protocol/AGENTS.local.md` is absent, an existing local profile block is left untouched. Existing `AGENTS.md` content is preserved around the Tenacior blocks; the local profile block is where instructions you want kept alongside the protocol belong.
- **Caveats:**
  - OpenCode also reads compatibility skills from `~/.claude/skills/` and `~/.agents/skills/`, but the installer writes its own copy under `~/.config/opencode/skills/`, which wins by precedence.
  - OpenCode uses `OPENCODE_CONFIG_DIR` or `XDG_CONFIG_HOME/opencode` when set. `OPENCODE_CONFIG_DIR` and `XDG_CONFIG_HOME` are used literally, matching OpenCode's own resolution (no tilde expansion).
- **Removal:** remove the protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and the local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) from `AGENTS.md`. Keep the rest of the file, and delete `AGENTS.md` only if those blocks were its only content. Delete the skill directories listed in `skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh opencode` (Windows: `install.bat opencode`).

### Codex CLI

Codex CLI reads global instructions from `$CODEX_HOME/AGENTS.md` (`~/.codex/AGENTS.md` by default; `%USERPROFILE%\.codex\AGENTS.md` on Windows) and global skills from `~/.agents/skills/` (`%USERPROFILE%\.agents\skills\` on Windows). Codex does not expand `@` imports in `AGENTS.md` and has no native `AGENTS.local.md`; the installer manages a protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and a local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) in `AGENTS.md`, preserving existing content, and does not create `AGENTS.local.md`.

- **Aliases:** `codex`, `codex-cli`
- **Install:** `./install.sh codex` (Windows: `install.bat codex`)
- **Writes:** the protocol and local profile blocks in `AGENTS.md`, the skill directories, and `~/.agents/skills/.tenacior-managed`, a manifest listing the skills Tenacior manages.
- **Local profile:** written into a marked block in `AGENTS.md`; when `protocol/AGENTS.local.md` is absent, an existing local profile block is left untouched. Existing `AGENTS.md` content is preserved around the Tenacior blocks; the local profile block is where instructions you want kept alongside the protocol belong.
- **Caveats:**
  - If `AGENTS.override.md` exists in the Codex home directory, Codex reads it instead of `AGENTS.md`, and the installer warns.
  - `CODEX_HOME` is used literally, matching Codex's own resolution (no tilde expansion). Codex uses `CODEX_HOME` when set.
  - The installer writes skills to `~/.agents/skills/`, Codex's documented user skills location; `$CODEX_HOME/skills/` is a deprecated fallback and is not used.
  - Codex caps combined global and project instructions at `project_doc_max_bytes` (32 KiB by default); raise it in `config.toml` if your project `AGENTS.md` is large.
- **Removal:** remove the protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and the local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) from `AGENTS.md`. Keep the rest of the file, and delete `AGENTS.md` only if those blocks were its only content. Delete the skill directories listed in `~/.agents/skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh codex` (Windows: `install.bat codex`).

### Gemini CLI

Gemini CLI reads global context from `~/.gemini/GEMINI.md` (`$GEMINI_CLI_HOME/.gemini/GEMINI.md` when `GEMINI_CLI_HOME` is set; `%USERPROFILE%\.gemini\GEMINI.md` on Windows) and global skills from `~/.gemini/skills/` (`$GEMINI_CLI_HOME/.gemini/skills/` when set). Gemini CLI has no native `AGENTS.local.md`; the installer manages a protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and a local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) in `GEMINI.md`, preserving existing content, and does not create `AGENTS.local.md`.

- **Aliases:** `gemini`, `gemini-cli`
- **Install:** `./install.sh gemini` (Windows: `install.bat gemini`)
- **Writes:** the protocol and local profile blocks in `GEMINI.md`, the skill directories, and `skills/.tenacior-managed`, a manifest listing the skills Tenacior manages.
- **Local profile:** written into a marked block in `GEMINI.md`; when `protocol/AGENTS.local.md` is absent, an existing local profile block is left untouched. Existing `GEMINI.md` content is preserved around the Tenacior blocks; the local profile block is where instructions you want kept alongside the protocol belong.
- **Caveats:**
  - `GEMINI_CLI_HOME` replaces the home directory and is used literally, matching Gemini CLI's own resolution (no tilde expansion). Gemini CLI uses `GEMINI_CLI_HOME` as its home directory when set.
  - The installer targets the default `GEMINI.md`; if you changed `context.fileName` in `settings.json`, adjust accordingly.
  - Gemini CLI also reads user skills from `~/.agents/skills/` and gives that alias precedence over `~/.gemini/skills/`; if you also install Codex (which writes `~/.agents/skills/`), rerun both installers after pulling updates so the copy Gemini prefers stays current.
- **Removal:** remove the protocol block (`<!-- tenacior:start -->` through `<!-- tenacior:end -->`) and the local profile block (`<!-- tenacior:local:start -->` through `<!-- tenacior:local:end -->`) from `GEMINI.md`. Keep the rest of the file, and delete `GEMINI.md` only if those blocks were its only content. Delete the skill directories listed in `skills/.tenacior-managed`, then delete the manifest file. Keep any skills you installed yourself.
- **Update:** `git pull`, then rerun `./install.sh gemini` (Windows: `install.bat gemini`).

## Other agents

Devin, Claude Code, Pi, Hermes, OpenCode, Codex CLI, and Gemini CLI have installers. Any agent that reads `AGENTS.md` and Agent Skills (`SKILL.md`) files can use the protocol manually:

1. Copy `protocol/AGENTS.md` into the agent's global instructions, replacing the agent's main `AGENTS.md`. If the agent only reads project-level instructions, place it at the project root instead. Keep anything you want preserved in `protocol/AGENTS.local.md`.
2. If you use a local profile, copy `protocol/AGENTS.local.md` where the agent can read it, or append it to the global instructions when the agent has no separate import mechanism.
3. Copy each skill directory (every top-level directory containing `SKILL.md`) into the agent's skills directory.

For Hermes specifically, project-level `AGENTS.md` is native; for a global manual install, add the protocol to `$HERMES_HOME/SOUL.md` and the skills to `$HERMES_HOME/skills/`. For OpenCode specifically, project-level `AGENTS.md` is native; for a global manual install, add the protocol and local profile to `~/.config/opencode/AGENTS.md` (or the directory selected by `OPENCODE_CONFIG_DIR` or `XDG_CONFIG_HOME`) and the skills to `~/.config/opencode/skills/`. For Codex CLI specifically, project-level `AGENTS.md` is native; for a global manual install, add the protocol and local profile to `~/.codex/AGENTS.md` (or `$CODEX_HOME/AGENTS.md`) and the skills to `~/.agents/skills/`. For Gemini CLI specifically, project-level `GEMINI.md` is native; for a global manual install, add the protocol and local profile to `~/.gemini/GEMINI.md` (or `$GEMINI_CLI_HOME/.gemini/GEMINI.md`) and the skills to `~/.gemini/skills/`.

Adding first-class support for another agent is an installer adapter, not a separate copy of the protocols.

## Local profile

Tenacior is designed to replace/overwrite instructions in the main `AGENTS.md` with `protocol/AGENTS.md`. Anything you want preserved belongs in `AGENTS.local.md` (in this repo, `protocol/AGENTS.local.md`), not in the main `AGENTS.md`. The public core in `protocol/AGENTS.md` stays org-neutral. Put the facts that are specific to your organization or project in `protocol/AGENTS.local.md`:

1. Copy `protocol/AGENTS.local.example.md` to `protocol/AGENTS.local.md`.
2. Fill in the organization profile (name, mission, website, source material, designated release signers, key custody, commit signing method, supported systems, units preference, license policy) and any personal rules.
3. Run the installer for your agent (`./install.sh devin`, `./install.sh claude`, `./install.sh pi`, `./install.sh hermes`, `./install.sh opencode`, `./install.sh codex`, or `./install.sh gemini`).

The installer copies `protocol/AGENTS.local.md` when it exists. When it does not, an existing local profile at the target is left untouched. Each agent section under [Agents](#agents) describes how that agent receives the local profile and any caveats. Rerunning the installer rewrites the installed `AGENTS.md` from `protocol/AGENTS.md`, so make personal changes in `protocol/AGENTS.local.md` rather than in the installed `AGENTS.md`.

## Trust and removal

The installers are small shell and batch scripts, with a PowerShell helper on Windows for the Hermes `SOUL.md`, OpenCode and Codex `AGENTS.md`, and Gemini CLI `GEMINI.md` blocks. They write into your agent's config from this repository. They run from your local clone, make no network requests, and collect no telemetry. They do not install hooks, start background processes, or touch shell profiles and system settings.

Existing skill directories that match a Tenacior skill are replaced; stale entries listed in the manifest are pruned. Other skill directories are left alone. For Devin, Claude Code, and Pi, the main `AGENTS.md` at the target is replaced with `protocol/AGENTS.md`; anything you want preserved belongs in `protocol/AGENTS.local.md`. The installer and test scripts, including the PowerShell helper, are MIT licensed in `LICENSE-CODE`; the tests in `tests/` cover the paths the installers write.

Each agent section under [Agents](#agents) lists what the installer writes for that agent, where its manifest lives, and how to remove it.

## Staying up to date

1. `git pull` this repo.
2. Run the installer for your agent: `./install.sh devin`, `./install.sh claude`, `./install.sh pi`, `./install.sh hermes`, `./install.sh opencode`, `./install.sh codex`, or `./install.sh gemini` (or `install.bat devin` / `install.bat claude` / `install.bat pi` / `install.bat hermes` / `install.bat opencode` / `install.bat codex` / `install.bat gemini` on Windows).

The installer copies `protocol/AGENTS.md` into the agent's global config, copies `protocol/AGENTS.local.md` when present, and mirrors every skill into the agent's skills directory. Skills removed from the repo get pruned from the target; skills you installed yourself are never touched. **Edits to the installed `AGENTS.md` are overwritten on update** for Devin, Claude Code, and Pi (block-based agents get their managed block updated), so keep personal instructions in `protocol/AGENTS.local.md`. If you skip skills with `--skip`, pass the same option when updating to keep them skipped; without it, the full skill set is installed again. A target directory can be passed after the agent for testing or non-default setups. See each agent section under [Agents](#agents) for that agent's config paths, profile mechanism, and managed blocks.

## Keeping agent attention

Tenacior is designed to be attended rather than used as an autonomous driver: its performance depends on prompt interrupts and the user's intuition.

At the start of a task, it helps to end the prompt with `Follow both AGENTS.md and protocol strictly.` rather than trusting the agent to reach for the protocol on its own. The effect depends on the model, but it costs one sentence and keeps attention on the workflow.

Long sessions and large edits make it easy for an agent to skim its own work. When that happens, paste this into the agent's chat as an interrupt:

```text
Review that edit carefully; trace logic; find faulty logic; look for edge cases; enumerate many possibilities; especially if math-heavy; fix any findings (including nits), then continue as you normally would
```

This is a manual check, not a skill, and that is deliberate. A skill only runs when the agent decides to invoke it; a pasted interrupt puts the review in front of the model at the moment it matters. Use it after a large edit, after a long stretch without a review, or when the change is math-heavy or edge-case-heavy.

### Hook guides

The interrupt above works in any agent when pasted manually. Agents with lifecycle hooks can inject the same text automatically after edits. These guides are optional and manual: agent settings files hold personal configuration, so the installer leaves them untouched.

#### Devin CLI

Add this `"hooks"` object to `~/.config/devin/config.json` (`%APPDATA%\devin\config.json` on Windows), creating the file if needed. If the file already has settings, keep them: merge `"hooks"` into the existing object, and add the `PostToolUse` entry to any existing `PostToolUse` list instead of replacing it.

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "^(edit|write|apply_patch|notebook_edit)$",
        "hooks": [
          {
            "type": "command",
            "command": "printf '%s' '{\"hookSpecificOutput\":{\"hookEventName\":\"PostToolUse\",\"additionalContext\":\"Review that edit carefully; trace logic; find faulty logic; look for edge cases; enumerate many possibilities; especially if math-heavy; fix any findings (including nits), then continue as you normally would\"}}'"
          }
        ]
      }
    ]
  }
}
```

The matcher covers the documented file-editing tools: `edit`, `write`, `apply_patch`, and `notebook_edit`. Devin collects hooks from all sources and runs them together, so existing hooks keep working. Run `/hooks` in Devin to confirm the hook is loaded; it lists active hooks and their source files. To disable it, remove the entry from `config.json` (and the `"hooks"` object if you added it only for this).

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the repository layout, testing, conventions, and how to add a skill.

## Source material

The Rigiity handbook at [docs.rigiity.com](https://docs.rigiity.com) is the public source material behind these protocols. It is written for Rigiity's teams; read it as the standard behind the skills. Not every skill has a corresponding handbook page; some are independent, self-contained practices. These skills complement the handbook; they don't replace it.

## Attribution and license

Tenacior protocols, created by [Rigiity](https://rigiity.com). Using them implies no affiliation, partnership, endorsement, or responsibility by Rigiity.

- Protocol text and skills: Creative Commons Attribution 4.0 International (CC BY 4.0). See `LICENSE`.
- Installer and test scripts: MIT License. See `LICENSE-CODE`.
- See `NOTICE` for attribution details.

The Rigiity handbook at docs.rigiity.com is Rigiity's documentation and carries its own license.
