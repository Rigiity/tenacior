#!/usr/bin/env bash
# Tenacior protocols installer: copies the shared protocol into the selected
# coding agent's global config directory.
# Usage: install.sh <agent> [target-root]
#   agents: devin, claude (alias: claude-code), pi

if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi

if [ "${BASH_SOURCE[0]}" != "$0" ]; then
  >&2 echo "error: install.sh must be executed, not sourced; sourcing would change your shell's options and could exit it"
  >&2 echo "       run it as: ./install.sh <devin|claude|pi> [target-root]"
  return 1
fi

set -euo pipefail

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

Arguments:
  agent        Which agent to install for.
  target-root  Optional override for the agent's global config directory.

Examples:
  ./install.sh devin
  ./install.sh claude
  ./install.sh pi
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
  >&2 echo "error: no agent specified; choose one of: devin, claude, pi"
  >&2 usage
  exit 1
fi

AGENT="$1"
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
  *)
    >&2 echo "error: unknown agent '$AGENT'; choose one of: devin, claude, pi"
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
  esac
}

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || die "could not resolve the installer's own directory; run it from the cloned repo"

if [ "$#" -eq 2 ]; then
  TARGET_ROOT="$2"
else
  TARGET_ROOT="$(default_target "$AGENT")" || die "cannot resolve the default target for $AGENT_LABEL; set HOME (and CLAUDE_CONFIG_DIR or PI_CODING_AGENT_DIR when applicable) or pass the target root as the second argument"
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
  die "refusing to use the filesystem root as the target root; pass a real directory like ~/.config/devin, ~/.claude, or ~/.pi/agent"
fi

PROTOCOL_DIR="$REPO_ROOT/protocol"
AGENTS_SRC="$PROTOCOL_DIR/AGENTS.md"
LOCAL_SRC="$PROTOCOL_DIR/AGENTS.local.md"
PI_APPEND_HEADER='<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->'
if [ ! -f "$AGENTS_SRC" ]; then
  die "source file not found: $AGENTS_SRC
       the repo must contain protocol/AGENTS.md; re-clone the repo or restore the file"
fi

echo "Tenacior protocols installer"
echo "  agent:  $AGENT_LABEL"
echo "  repo:   $REPO_ROOT"
echo "  target: $TARGET_ROOT"
echo

mkdir -p "$TARGET_ROOT" || die "could not create target directory: $TARGET_ROOT (check permissions, or whether a file exists at that path)"

cp "$AGENTS_SRC" "$TARGET_ROOT/AGENTS.md" || die "could not write $TARGET_ROOT/AGENTS.md (check permissions, or a read-only flag on the target file)"
echo "  AGENTS.md  written ($(wc -c < "$TARGET_ROOT/AGENTS.md") bytes)"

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

if [ "$PI_APPEND_PROFILE" -eq 1 ]; then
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

TARGET_SKILLS="$TARGET_ROOT/skills"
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
