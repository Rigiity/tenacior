#!/usr/bin/env bash
# Tenacior protocols installer: copies the shared protocol into the selected
# coding agent's global config directory.
# Usage: install.sh <agent> [target-root]
#   agents: devin, claude (alias: claude-code), pi, hermes, opencode, codex (alias: codex-cli), gemini (alias: gemini-cli)

if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi

if [ "${BASH_SOURCE[0]}" != "$0" ]; then
  >&2 echo "error: install.sh must be executed, not sourced; sourcing would change your shell's options and could exit it"
  >&2 echo "       run it as: ./install.sh <devin|claude|pi|hermes|opencode|codex|gemini> [target-root]"
  return 1
fi

set -euo pipefail

INSTALL_TMP_DIR=""
cleanup_install_tmp() {
  if [ -n "$INSTALL_TMP_DIR" ]; then
    rm -rf "${INSTALL_TMP_DIR:?}" || true
    INSTALL_TMP_DIR=""
  fi
}
trap cleanup_install_tmp EXIT

die() {
  >&2 echo "error: $*"
  exit 1
}

join() {
  local out="" item
  for item in "$@"; do
    if [ -z "$out" ]; then out="$item"; else out="$out, $item"; fi
  done
  echo "$out"
}

usage() {
  cat <<'EOF'
Usage: install.sh <agent> [target-root]

Install the Tenacior protocols into a coding agent's global config.

Agents:
  devin    Devin CLI (~/.config/devin; Windows: %APPDATA%\devin)
  claude   Claude Code (~/.claude, or $CLAUDE_CONFIG_DIR; alias: claude-code)
  pi       Pi coding agent (~/.pi/agent, or $PI_CODING_AGENT_DIR; Windows: %USERPROFILE%\.pi\agent)
  hermes   Hermes Agent (~/.hermes, or $HERMES_HOME; Windows: %LOCALAPPDATA%\hermes)
  opencode OpenCode (~/.config/opencode, or $OPENCODE_CONFIG_DIR / $XDG_CONFIG_HOME/opencode; Windows: %USERPROFILE%\.config\opencode)
  codex    Codex CLI (~/.codex, or $CODEX_HOME; skills in ~/.agents/skills; alias: codex-cli)
  gemini   Gemini CLI (~/.gemini, or $GEMINI_CLI_HOME/.gemini; alias: gemini-cli)

Arguments:
  agent        Which agent to install for.
  target-root  Optional override for the agent's global config directory.

Examples:
  ./install.sh devin
  ./install.sh claude
  ./install.sh pi
  ./install.sh hermes
  ./install.sh opencode
  ./install.sh codex
  ./install.sh gemini
  ./install.sh claude /tmp/claude-config
EOF
}

for arg in "$@"; do
  case "$arg" in
    -h|--help)
      usage
      exit 0
      ;;
  esac
done

if [ "$#" -eq 0 ]; then
  >&2 echo "error: no agent specified; choose one of: devin, claude, pi, hermes, opencode, codex, gemini"
  >&2 usage
  exit 1
fi

AGENT="$1"
BLOCK_MODE=""
case "$AGENT" in
  devin)
    AGENT_LABEL="Devin"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    ;;
  claude|claude-code)
    AGENT_LABEL="Claude Code"
    NEEDS_CLAUDE_SHIM=1
    PI_APPEND_PROFILE=0
    ;;
  pi)
    AGENT_LABEL="Pi"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=1
    ;;
  hermes)
    AGENT_LABEL="Hermes"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="hermes"
    ;;
  opencode)
    AGENT_LABEL="OpenCode"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="opencode"
    ;;
  codex|codex-cli)
    AGENT_LABEL="Codex CLI"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="codex"
    ;;
  gemini|gemini-cli)
    AGENT_LABEL="Gemini CLI"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="gemini"
    ;;
  *)
    >&2 echo "error: unknown agent '$AGENT'; choose one of: devin, claude, pi, hermes, opencode, codex, gemini"
    >&2 usage
    exit 1
    ;;
esac

if [ "$#" -gt 2 ]; then
  >&2 echo "error: got $# arguments, but this installer takes at most two: an agent and an optional target root"
  >&2 usage
  exit 1
fi

default_target() {
  case "$1" in
    devin)
      [ -n "${HOME:-}" ] || return 1
      printf '%s\n' "$HOME/.config/devin"
      ;;
    claude|claude-code)
      if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
        printf '%s\n' "$CLAUDE_CONFIG_DIR"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.claude"
      else
        return 1
      fi
      ;;
    pi)
      if [ -n "${PI_CODING_AGENT_DIR:-}" ]; then
        case "$PI_CODING_AGENT_DIR" in
          "~")
            [ -n "${HOME:-}" ] || return 1
            printf '%s\n' "$HOME"
            ;;
          "~/"*)
            [ -n "${HOME:-}" ] || return 1
            printf '%s\n' "$HOME/${PI_CODING_AGENT_DIR:2}"
            ;;
          *)
            printf '%s\n' "$PI_CODING_AGENT_DIR"
            ;;
        esac
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.pi/agent"
      else
        return 1
      fi
      ;;
    hermes)
      if [ -n "${HERMES_HOME:-}" ]; then
        case "$HERMES_HOME" in
          "~")
            [ -n "${HOME:-}" ] || return 1
            printf '%s\n' "$HOME"
            ;;
          "~/"*)
            [ -n "${HOME:-}" ] || return 1
            printf '%s\n' "$HOME/${HERMES_HOME:2}"
            ;;
          *)
            printf '%s\n' "$HERMES_HOME"
            ;;
        esac
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.hermes"
      else
        return 1
      fi
      ;;
    opencode)
      if [ -n "${OPENCODE_CONFIG_DIR:-}" ]; then
        printf '%s\n' "$OPENCODE_CONFIG_DIR"
      elif [ -n "${XDG_CONFIG_HOME:-}" ]; then
        local xdg_config_home="$XDG_CONFIG_HOME"
        while [ "${xdg_config_home%/}" != "$xdg_config_home" ]; do
          xdg_config_home="${xdg_config_home%/}"
        done
        printf '%s/opencode\n' "$xdg_config_home"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.config/opencode"
      else
        return 1
      fi
      ;;
    codex|codex-cli)
      if [ -n "${CODEX_HOME:-}" ]; then
        printf '%s\n' "$CODEX_HOME"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.codex"
      else
        return 1
      fi
      ;;
    gemini|gemini-cli)
      if [ -n "${GEMINI_CLI_HOME:-}" ]; then
        local gemini_home="$GEMINI_CLI_HOME"
        while [ "${gemini_home%/}" != "$gemini_home" ]; do
          gemini_home="${gemini_home%/}"
        done
        printf '%s/.gemini\n' "$gemini_home"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.gemini"
      else
        return 1
      fi
      ;;
  esac
}

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || die "could not resolve the installer's own directory; run it from the cloned repo"

if [ "$#" -eq 2 ]; then
  TARGET_ROOT="$2"
else
  TARGET_ROOT="$(default_target "$AGENT")" || die "cannot resolve the default target for $AGENT_LABEL; set HOME (and CLAUDE_CONFIG_DIR, PI_CODING_AGENT_DIR, HERMES_HOME, OPENCODE_CONFIG_DIR, XDG_CONFIG_HOME, CODEX_HOME, or GEMINI_CLI_HOME when applicable) or pass the target root as the second argument"
fi

if [ -z "$TARGET_ROOT" ]; then
  die "target root is empty; pass a directory as the second argument, or leave it off to use the default for $AGENT_LABEL"
fi
case "$TARGET_ROOT" in
  -*) die "target root '$TARGET_ROOT' starts with '-', which looks like an option; pass a real directory path" ;;
esac
while [ "${TARGET_ROOT%/}" != "$TARGET_ROOT" ]; do
  TARGET_ROOT="${TARGET_ROOT%/}"
done
if [ -z "$TARGET_ROOT" ]; then
  die "refusing to use the filesystem root as the target root; pass a real directory like ~/.config/devin, ~/.claude, ~/.pi/agent, ~/.hermes, ~/.config/opencode, ~/.codex, or ~/.gemini"
fi

if [ "$BLOCK_MODE" = "codex" ]; then
  if [ -z "${HOME:-}" ]; then
    die "cannot resolve the Codex skills directory; Codex reads user skills from ~/.agents/skills, so set HOME (it is independent of CODEX_HOME and the target root)"
  fi
  TARGET_SKILLS="$HOME/.agents/skills"
else
  TARGET_SKILLS="$TARGET_ROOT/skills"
fi

PROTOCOL_DIR="$REPO_ROOT/protocol"
AGENTS_SRC="$PROTOCOL_DIR/AGENTS.md"
LOCAL_SRC="$PROTOCOL_DIR/AGENTS.local.md"
PI_APPEND_HEADER='<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->'
if [ ! -f "$AGENTS_SRC" ]; then
  die "source file not found: $AGENTS_SRC
       the repo must contain protocol/AGENTS.md; re-clone the repo or restore the file"
fi
if [ ! -r "$AGENTS_SRC" ]; then
  die "could not read $AGENTS_SRC (check permissions)"
fi

echo "Tenacior protocols installer"
echo "  agent:  $AGENT_LABEL"
echo "  repo:   $REPO_ROOT"
echo "  target: $TARGET_ROOT"
if [ "$TARGET_SKILLS" != "$TARGET_ROOT/skills" ]; then
  echo "  skills: $TARGET_SKILLS"
fi
echo

mkdir -p "$TARGET_ROOT" || die "could not create target directory: $TARGET_ROOT (check permissions, or whether a file exists at that path)"

if [ -z "$BLOCK_MODE" ]; then
  cp "$AGENTS_SRC" "$TARGET_ROOT/AGENTS.md" || die "could not write $TARGET_ROOT/AGENTS.md (check permissions, or a read-only flag on the target file)"
  echo "  AGENTS.md  written ($(wc -c < "$TARGET_ROOT/AGENTS.md") bytes)"
fi

install_pi_local() {
  local append_md="$TARGET_ROOT/APPEND_SYSTEM.md"
  if [ ! -f "$LOCAL_SRC" ]; then
    echo "  AGENTS.local.md  not present in repo; any existing APPEND_SYSTEM.md at the target is left untouched"
    return 0
  fi
  if [ ! -r "$LOCAL_SRC" ]; then
    die "could not read $LOCAL_SRC (check permissions)"
  fi
  if [ -d "$append_md" ]; then
    >&2 echo "warning: $append_md is a directory; the local profile was not installed"
    return 0
  fi
  if [ -e "$append_md" ] && [ ! -f "$append_md" ]; then
    >&2 echo "warning: $append_md exists but is not a regular file; the local profile was not installed"
    return 0
  fi
  if [ -f "$append_md" ]; then
    if [ ! -r "$append_md" ]; then
      die "could not read $append_md (check permissions)"
    fi
    local first_line=""
    IFS= read -r first_line < "$append_md" || true
    first_line="${first_line%$'\r'}"
    if [ "$first_line" != "$PI_APPEND_HEADER" ]; then
      >&2 echo "warning: $append_md already exists and is not managed by Tenacior; the local profile was not installed"
      >&2 echo "         move your existing content into protocol/AGENTS.local.md, or merge the local profile manually"
      return 0
    fi
  fi
  {
    printf '%s\n' "$PI_APPEND_HEADER"
    cat "$LOCAL_SRC"
  } > "$append_md" || die "could not write $append_md (check permissions, or a read-only flag on the target file)"
  echo "  APPEND_SYSTEM.md  written (local profile, $(wc -c < "$append_md") bytes)"
}

warn_pi_override() {
  if [ -f "$TARGET_ROOT/AGENTS.override.md" ]; then
    >&2 echo "warning: $TARGET_ROOT/AGENTS.override.md exists; Pi reads it instead of AGENTS.md in that directory"
  fi
}

warn_codex_override() {
  if [ -f "$TARGET_ROOT/AGENTS.override.md" ]; then
    >&2 echo "warning: $TARGET_ROOT/AGENTS.override.md exists; Codex reads it instead of AGENTS.md in that directory"
  fi
}

upsert_block() {
  local input="$1"
  local output="$2"
  local start_marker="$3"
  local end_marker="$4"
  local source="$5"
  local label="$6"
  local display="$7"
  local start_count end_count start_line end_line

  if [ ! -r "$source" ]; then
    die "could not read $source (check permissions)"
  fi

  start_count="$(grep -cF -- "$start_marker" "$input" || true)"
  end_count="$(grep -cF -- "$end_marker" "$input" || true)"
  if [ "$start_count" -gt 1 ] || [ "$end_count" -gt 1 ]; then
    die "$display has multiple Tenacior $label markers; keep one block and re-run the installer"
  fi
  if [ "$start_count" -eq 1 ] && [ "$end_count" -eq 0 ]; then
    die "$display has a Tenacior $label start marker but no end marker; fix or remove the block and re-run the installer"
  fi
  if [ "$end_count" -eq 1 ] && [ "$start_count" -eq 0 ]; then
    die "$display has a Tenacior $label end marker but no start marker; fix or remove the block and re-run the installer"
  fi

  if [ "$start_count" -eq 1 ]; then
    start_line="$(grep -nF -- "$start_marker" "$input" | head -n 1 | cut -d: -f1)"
    end_line="$(grep -nF -- "$end_marker" "$input" | head -n 1 | cut -d: -f1)"
    if [ "$end_line" -lt "$start_line" ]; then
      die "$display has a Tenacior $label end marker before the start marker; fix or remove the block and re-run the installer"
    fi
    SOURCE_FILE="$source" awk -v start="$start_marker" -v end="$end_marker" '
      function clean(line) { sub(/\r$/, "", line); return line }
      function print_block(  line) {
        print start
        while ((getline line < ENVIRON["SOURCE_FILE"]) > 0) print line
        close(ENVIRON["SOURCE_FILE"])
        print end
      }
      {
        line = $0
        if (clean(line) == start && !replaced) {
          print_block()
          replaced = 1
          skip = 1
          next
        }
        if (skip) {
          if (clean(line) == end) {
            skip = 0
            ended = 1
          }
          next
        }
        print line
      }
      END { if (!replaced || !ended) exit 1 }
    ' "$input" > "$output" || die "could not prepare the updated $display (check that the Tenacior $label markers are on their own lines)"
    BLOCK_ACTION="updated"
  else
    {
      cat "$input"
      if [ -s "$input" ]; then
        if [ -n "$(tail -c 1 "$input")" ]; then
          printf '\n'
        fi
        printf '\n'
      fi
      printf '%s\n' "$start_marker"
      cat "$source"
      printf '\n'
      printf '%s\n' "$end_marker"
    } > "$output" || die "could not prepare the updated $display"
    BLOCK_ACTION="added"
  fi
}

install_hermes_soul() {
  local soul_md="$TARGET_ROOT/SOUL.md"
  local protocol_start="<!-- tenacior:start -->"
  local protocol_end="<!-- tenacior:end -->"
  local local_start="<!-- tenacior:local:start -->"
  local local_end="<!-- tenacior:local:end -->"

  if [ -d "$soul_md" ]; then
    >&2 echo "warning: $soul_md is a directory; Hermes expects a file there, so the Tenacior protocol was not installed"
    return 0
  fi
  if [ -e "$soul_md" ] && [ ! -f "$soul_md" ]; then
    >&2 echo "warning: $soul_md exists but is not a regular file; the Tenacior protocol was not installed"
    return 0
  fi
  if [ ! -f "$soul_md" ]; then
    >&2 echo "warning: $soul_md not found; Hermes seeds SOUL.md on first run, so start Hermes once and re-run the installer to add the Tenacior protocol"
    return 0
  fi
  if [ ! -r "$soul_md" ]; then
    die "could not read $soul_md (check permissions)"
  fi
  if [ ! -s "$soul_md" ] || ! grep -q '[^[:space:]]' "$soul_md"; then
    >&2 echo "warning: $soul_md is empty; Hermes falls back to its default identity. Add your identity text or delete the file and let Hermes seed it, then re-run the installer to add the Tenacior protocol"
    return 0
  fi

  INSTALL_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/tenacior-hermes.XXXXXX")" || die "could not create a temporary directory for the Hermes SOUL.md update"
  local work="$INSTALL_TMP_DIR/SOUL.md"
  local next="$INSTALL_TMP_DIR/SOUL.next"
  local protocol_action local_action=""
  cp "$soul_md" "$work" || die "could not copy $soul_md into a temporary file"

  upsert_block "$work" "$next" "$protocol_start" "$protocol_end" "$AGENTS_SRC" "protocol" "$soul_md"
  protocol_action="$BLOCK_ACTION"
  mv "$next" "$work" || die "could not prepare the updated $soul_md"

  if [ -f "$LOCAL_SRC" ]; then
    if [ ! -r "$LOCAL_SRC" ]; then
      die "could not read $LOCAL_SRC (check permissions)"
    fi
    upsert_block "$work" "$next" "$local_start" "$local_end" "$LOCAL_SRC" "local profile" "$soul_md"
    local_action="$BLOCK_ACTION"
    mv "$next" "$work" || die "could not prepare the updated $soul_md"
  fi

  cat "$work" > "$soul_md" || die "could not write $soul_md (check permissions, or a read-only flag on the target file)"
  echo "  SOUL.md  Tenacior protocol block $protocol_action"
  if [ -n "$local_action" ]; then
    echo "  SOUL.md  local profile block $local_action"
  else
    echo "  AGENTS.local.md  not present in repo; any existing local profile block in SOUL.md is left untouched"
  fi
}

install_instruction_blocks() {
  local file="$1"
  local agent_name="$2"
  local tmp_label="$3"
  local display
  display="$(basename "$file")"
  local protocol_start="<!-- tenacior:start -->"
  local protocol_end="<!-- tenacior:end -->"
  local local_start="<!-- tenacior:local:start -->"
  local local_end="<!-- tenacior:local:end -->"

  if [ -d "$file" ]; then
    die "$file is a directory; $agent_name expects $display to be a file, so the Tenacior protocol was not installed; move or remove it and re-run the installer"
  fi
  if [ -e "$file" ] && [ ! -f "$file" ]; then
    die "$file exists but is not a regular file; $agent_name expects $display to be a file, so the Tenacior protocol was not installed; replace it with a file and re-run the installer"
  fi
  if [ -f "$file" ] && [ ! -r "$file" ]; then
    die "could not read $file (check permissions)"
  fi

  INSTALL_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/tenacior-$tmp_label.XXXXXX")" || die "could not create a temporary directory for the $agent_name $display update"
  local work="$INSTALL_TMP_DIR/$display"
  local next="$work.next"
  local protocol_action local_action=""
  if [ -f "$file" ]; then
    cp "$file" "$work" || die "could not copy $file into a temporary file"
  else
    : > "$work" || die "could not prepare a temporary file for $file"
  fi

  upsert_block "$work" "$next" "$protocol_start" "$protocol_end" "$AGENTS_SRC" "protocol" "$file"
  protocol_action="$BLOCK_ACTION"
  mv "$next" "$work" || die "could not prepare the updated $file"

  if [ -f "$LOCAL_SRC" ]; then
    if [ ! -r "$LOCAL_SRC" ]; then
      die "could not read $LOCAL_SRC (check permissions)"
    fi
    upsert_block "$work" "$next" "$local_start" "$local_end" "$LOCAL_SRC" "local profile" "$file"
    local_action="$BLOCK_ACTION"
    mv "$next" "$work" || die "could not prepare the updated $file"
  fi

  cat "$work" > "$file" || die "could not write $file (check permissions, or a read-only flag on the target file)"
  echo "  $display  Tenacior protocol block $protocol_action"
  if [ -n "$local_action" ]; then
    echo "  $display  local profile block $local_action"
  else
    echo "  AGENTS.local.md  not present in repo; any existing local profile block in $display is left untouched"
  fi
}

if [ "$BLOCK_MODE" = "hermes" ]; then
  install_hermes_soul
elif [ "$BLOCK_MODE" = "opencode" ]; then
  install_instruction_blocks "$TARGET_ROOT/AGENTS.md" "OpenCode" "opencode"
elif [ "$BLOCK_MODE" = "codex" ]; then
  install_instruction_blocks "$TARGET_ROOT/AGENTS.md" "Codex" "codex"
  warn_codex_override
elif [ "$BLOCK_MODE" = "gemini" ]; then
  install_instruction_blocks "$TARGET_ROOT/GEMINI.md" "Gemini CLI" "gemini"
elif [ "$PI_APPEND_PROFILE" -eq 1 ]; then
  install_pi_local
  warn_pi_override
elif [ -f "$LOCAL_SRC" ]; then
  cp "$LOCAL_SRC" "$TARGET_ROOT/AGENTS.local.md" || die "could not write $TARGET_ROOT/AGENTS.local.md (check permissions, or a read-only flag on the target file)"
  echo "  AGENTS.local.md  written ($(wc -c < "$TARGET_ROOT/AGENTS.local.md") bytes)"
else
  echo "  AGENTS.local.md  not present in repo; any existing local profile at the target is left untouched"
fi

install_claude_shim() {
  local claude_md="$TARGET_ROOT/CLAUDE.md"
  local start_marker="<!-- tenacior:start -->"
  local end_marker="<!-- tenacior:end -->"
  if [ -f "$claude_md" ]; then
    if grep -qF -- "$start_marker" "$claude_md"; then
      if ! grep -qF -- "$end_marker" "$claude_md"; then
        die "$claude_md has a Tenacior start marker but no end marker; fix or remove the block and re-run the installer"
      fi
      echo "  CLAUDE.md  import block already present"
      return 0
    fi
    if grep -qF -- "$end_marker" "$claude_md"; then
      die "$claude_md has a Tenacior end marker but no start marker; fix or remove the block and re-run the installer"
    fi
    if [ -s "$claude_md" ]; then
      printf '\n' >> "$claude_md" || die "could not write $claude_md (check permissions, or a read-only flag on the target file)"
    fi
  else
    : > "$claude_md" || die "could not write $claude_md (check permissions, or whether a directory exists at that path)"
  fi
  {
    echo "$start_marker"
    echo "@AGENTS.md"
    echo "@AGENTS.local.md"
    echo "$end_marker"
  } >> "$claude_md" || die "could not write $claude_md (check permissions, or a read-only flag on the target file)"
  echo "  CLAUDE.md  import block added (@AGENTS.md, @AGENTS.local.md)"
}

if [ "$NEEDS_CLAUDE_SHIM" -eq 1 ]; then
  install_claude_shim
fi

MANIFEST="$TARGET_SKILLS/.tenacior-managed"
OLD_MANIFEST="$TARGET_SKILLS/.rigiity-managed"
mkdir -p "$TARGET_SKILLS" || die "could not create skills directory: $TARGET_SKILLS (check permissions)"

if [ -f "$OLD_MANIFEST" ] && [ ! -f "$MANIFEST" ]; then
  mv "$OLD_MANIFEST" "$MANIFEST" || die "could not migrate the old skill manifest from $OLD_MANIFEST to $MANIFEST (check permissions in $TARGET_SKILLS)"
fi

skills=()
for dir in "$REPO_ROOT"/*/; do
  if [ -f "$dir/SKILL.md" ]; then
    skills+=("$(basename "$dir")")
  fi
done

pruned=()
if [ -f "$MANIFEST" ]; then
  while IFS= read -r name || [ -n "$name" ]; do
    case "$name" in
      "" | */* | . | ..) continue ;;
    esac
    if [ -d "$TARGET_SKILLS/$name" ] && { [ ! -d "$REPO_ROOT/$name" ] || [ ! -f "$REPO_ROOT/$name/SKILL.md" ]; }; then
      rm -rf "${TARGET_SKILLS:?}/$name"
      pruned+=("$name")
    fi
  done < "$MANIFEST"
fi

installed=()
updated=()
for name in "${skills[@]}"; do
  if [ -d "$TARGET_SKILLS/$name" ]; then
    rm -rf "${TARGET_SKILLS:?}/$name"
    updated+=("$name")
  else
    installed+=("$name")
  fi
  cp -a "$REPO_ROOT/$name" "$TARGET_SKILLS/$name" || die "could not install skill '$name' into $TARGET_SKILLS (check what exists at the target path and its permissions)"
done

: > "$MANIFEST" || die "could not write manifest file: $MANIFEST (check permissions)"
for name in "${skills[@]}"; do
  echo "$name" >> "$MANIFEST"
done

if [ -f "$OLD_MANIFEST" ]; then
  rm -f "$OLD_MANIFEST" || die "could not remove the old skill manifest at $OLD_MANIFEST (check permissions in $TARGET_SKILLS)"
fi

if [ "${#skills[@]}" -eq 0 ]; then
  echo "  skills     none found in the repo (no top-level directory contains a SKILL.md)"
else
  echo "  skills     ${#skills[@]} in repo: ${#installed[@]} installed, ${#updated[@]} updated, ${#pruned[@]} pruned"
fi
if [ "${#installed[@]}" -gt 0 ]; then
  echo "             installed: $(join "${installed[@]}")"
fi
if [ "${#pruned[@]}" -gt 0 ]; then
  echo "             pruned: $(join "${pruned[@]}")"
fi
