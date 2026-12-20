#!/usr/bin/env bash
# Tenacior protocols installer: copies the shared protocol into the selected
# coding agent's global config directory.
# Usage: install.sh [--skip <skill[,skill...]>]... <agent> [target-root]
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

AGENT_LIST="devin, claude, pi, hermes, opencode, codex, gemini"
PROTOCOL_START='<!-- tenacior:start -->'
PROTOCOL_END='<!-- tenacior:end -->'
LOCAL_START='<!-- tenacior:local:start -->'
LOCAL_END='<!-- tenacior:local:end -->'

INSTALL_TMP_DIR=""
INSTALL_TMP_FILE=""
cleanup_install_tmp() {
  if [ -n "$INSTALL_TMP_FILE" ]; then
    rm -f "$INSTALL_TMP_FILE" || true
    INSTALL_TMP_FILE=""
  fi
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
Usage: install.sh [--skip <skill[,skill...]>]... <agent> [target-root]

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

Options:
  --skip <skill[,skill...]>  Skip installing specific skills; repeatable.
                             A Tenacior-managed copy at the target is removed;
                             user-owned skills are left untouched. The tenacior
                             skill cannot be skipped.
  -h, --help                 Show this help.

Examples:
  ./install.sh devin
  ./install.sh claude
  ./install.sh pi
  ./install.sh hermes
  ./install.sh opencode
  ./install.sh codex
  ./install.sh gemini
  ./install.sh claude /tmp/claude-config
  ./install.sh devin --skip math,review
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

AGENT=""
RAW_TARGET=""
TARGET_SET=0
POSITIONAL_COUNT=0
SKIP_VALUES=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --skip)
      if [ "$#" -lt 2 ] || [ -z "$2" ]; then
        die "--skip requires a comma-separated list of skill names, for example: --skip math,review"
      fi
      SKIP_VALUES+=("$2")
      shift 2
      ;;
    --skip=*)
      skip_value="${1#--skip=}"
      if [ -z "$skip_value" ]; then
        die "--skip requires a comma-separated list of skill names, for example: --skip math,review"
      fi
      SKIP_VALUES+=("$skip_value")
      shift
      ;;
    -*)
      if [ "$POSITIONAL_COUNT" -eq 0 ]; then
        die "unknown option '$1'; supported options: --skip <skill[,skill...]>, --help"
      fi
      if [ "$POSITIONAL_COUNT" -eq 1 ]; then
        die "target root '$1' starts with '-', which looks like an option; pass a real directory path (or use --skip <skill[,skill...]>)"
      fi
      POSITIONAL_COUNT=$((POSITIONAL_COUNT + 1))
      shift
      ;;
    *)
      case "$POSITIONAL_COUNT" in
        0) AGENT="$1" ;;
        1)
          RAW_TARGET="$1"
          TARGET_SET=1
          ;;
      esac
      POSITIONAL_COUNT=$((POSITIONAL_COUNT + 1))
      shift
      ;;
  esac
done

if [ "$POSITIONAL_COUNT" -eq 0 ]; then
  >&2 echo "error: no agent specified; choose one of: $AGENT_LIST"
  >&2 usage
  exit 1
fi
if [ "$POSITIONAL_COUNT" -gt 2 ]; then
  >&2 echo "error: got $POSITIONAL_COUNT positional arguments, but this installer takes at most two: an agent and an optional target root"
  >&2 usage
  exit 1
fi

AGENT_KEY=""
BLOCK_MODE=""
BLOCK_AGENT_NAME=""
BLOCK_TARGET_NAME=""
OVERRIDE_WARNING_AGENT=""
SKILLS_HOME_PATH=""
SKILLS_HOME_AGENT=""
SKILLS_HOME_NOTE=""
case "$AGENT" in
  devin)
    AGENT_KEY="devin"
    AGENT_LABEL="Devin"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    ;;
  claude|claude-code)
    AGENT_KEY="claude"
    AGENT_LABEL="Claude Code"
    NEEDS_CLAUDE_SHIM=1
    PI_APPEND_PROFILE=0
    ;;
  pi)
    AGENT_KEY="pi"
    AGENT_LABEL="Pi"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=1
    OVERRIDE_WARNING_AGENT="Pi"
    ;;
  hermes)
    AGENT_KEY="hermes"
    AGENT_LABEL="Hermes"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="hermes"
    BLOCK_AGENT_NAME="Hermes"
    BLOCK_TARGET_NAME="SOUL.md"
    ;;
  opencode)
    AGENT_KEY="opencode"
    AGENT_LABEL="OpenCode"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="opencode"
    BLOCK_AGENT_NAME="OpenCode"
    BLOCK_TARGET_NAME="AGENTS.md"
    ;;
  codex|codex-cli)
    AGENT_KEY="codex"
    AGENT_LABEL="Codex CLI"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="codex"
    BLOCK_AGENT_NAME="Codex"
    BLOCK_TARGET_NAME="AGENTS.md"
    OVERRIDE_WARNING_AGENT="Codex"
    SKILLS_HOME_PATH=".agents/skills"
    SKILLS_HOME_AGENT="Codex"
    SKILLS_HOME_NOTE=" (it is independent of CODEX_HOME and the target root)"
    ;;
  gemini|gemini-cli)
    AGENT_KEY="gemini"
    AGENT_LABEL="Gemini CLI"
    NEEDS_CLAUDE_SHIM=0
    PI_APPEND_PROFILE=0
    BLOCK_MODE="gemini"
    BLOCK_AGENT_NAME="Gemini CLI"
    BLOCK_TARGET_NAME="GEMINI.md"
    ;;
  *)
    >&2 echo "error: unknown agent '$AGENT'; choose one of: $AGENT_LIST"
    >&2 usage
    exit 1
    ;;
esac

expand_tilde() {
  local path="$1"
  case "$path" in
    "~")
      [ -n "${HOME:-}" ] || return 1
      printf '%s\n' "$HOME"
      ;;
    "~/"*)
      [ -n "${HOME:-}" ] || return 1
      printf '%s\n' "$HOME/${path:2}"
      ;;
    *)
      printf '%s\n' "$path"
      ;;
  esac
}

# Sets TRIMMED_PATH instead of printing so command substitution cannot strip trailing newlines.
trim_trailing_slashes() {
  TRIMMED_PATH="$1"
  while [ "${TRIMMED_PATH%/}" != "$TRIMMED_PATH" ]; do
    TRIMMED_PATH="${TRIMMED_PATH%/}"
  done
}

file_mode() {
  stat -c '%a' "$1" 2>/dev/null || stat -f '%Lp' "$1" 2>/dev/null
}

default_file_mode() {
  local mask
  mask="$(umask)"
  printf '%o\n' $(( 0666 & ~mask ))
}

# Replaces target through a same-directory temp file so a failed write cannot truncate it.
replace_file() {
  local source="$1"
  local target="$2"
  local error_message="could not write $target (check permissions, or a read-only flag on the target file)"
  local dir base mode tmp

  if [ -L "$target" ] || { [ -e "$target" ] && [ ! -f "$target" ]; } || { [ -f "$target" ] && [ ! -O "$target" ]; }; then
    cat "$source" > "$target" || die "$error_message"
    return 0
  fi
  if [ -e "$target" ] && [ ! -w "$target" ]; then
    die "$error_message"
  fi

  dir="$(dirname "$target")"
  base="$(basename "$target")"
  if ! tmp="$(mktemp "$dir/.$base.tenacior.XXXXXX" 2>/dev/null)"; then
    cat "$source" > "$target" || die "$error_message"
    return 0
  fi
  INSTALL_TMP_FILE="$tmp"

  if [ -e "$target" ]; then
    if ! mode="$(file_mode "$target")" || [ -z "$mode" ]; then
      rm -f "$tmp"
      INSTALL_TMP_FILE=""
      cat "$source" > "$target" || die "$error_message"
      return 0
    fi
  else
    mode="$(default_file_mode)"
  fi

  if ! cat "$source" > "$tmp"; then
    rm -f "$tmp"
    INSTALL_TMP_FILE=""
    die "$error_message"
  fi
  if [ -n "$mode" ] && ! chmod "$mode" "$tmp" 2>/dev/null; then
    rm -f "$tmp"
    INSTALL_TMP_FILE=""
    cat "$source" > "$target" || die "$error_message"
    return 0
  fi
  if ! mv -f "$tmp" "$target"; then
    rm -f "$tmp"
    INSTALL_TMP_FILE=""
    die "$error_message"
  fi
  INSTALL_TMP_FILE=""
}

default_target() {
  case "$AGENT_KEY" in
    devin)
      [ -n "${HOME:-}" ] || return 1
      printf '%s\n' "$HOME/.config/devin"
      ;;
    claude)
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
        expand_tilde "$PI_CODING_AGENT_DIR"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.pi/agent"
      else
        return 1
      fi
      ;;
    hermes)
      if [ -n "${HERMES_HOME:-}" ]; then
        expand_tilde "$HERMES_HOME"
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
        trim_trailing_slashes "$XDG_CONFIG_HOME"
        printf '%s/opencode\n' "$TRIMMED_PATH"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.config/opencode"
      else
        return 1
      fi
      ;;
    codex)
      if [ -n "${CODEX_HOME:-}" ]; then
        printf '%s\n' "$CODEX_HOME"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.codex"
      else
        return 1
      fi
      ;;
    gemini)
      if [ -n "${GEMINI_CLI_HOME:-}" ]; then
        trim_trailing_slashes "$GEMINI_CLI_HOME"
        printf '%s/.gemini\n' "$TRIMMED_PATH"
      elif [ -n "${HOME:-}" ]; then
        printf '%s\n' "$HOME/.gemini"
      else
        return 1
      fi
      ;;
  esac
}

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || die "could not resolve the installer's own directory; run it from the cloned repo"

REPO_SKILLS=()
for dir in "$REPO_ROOT"/*/; do
  if [ -f "$dir/SKILL.md" ]; then
    REPO_SKILLS+=("$(basename "$dir")")
  fi
done

trim_whitespace() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s\n' "$value"
}

repo_has_skill() {
  local candidate="$1" skill
  if [ "${#REPO_SKILLS[@]}" -eq 0 ]; then
    return 1
  fi
  for skill in "${REPO_SKILLS[@]}"; do
    if [ "$skill" = "$candidate" ]; then
      return 0
    fi
  done
  return 1
}

SKIP_SKILLS=()
is_skipped_skill() {
  local candidate="$1" skill
  if [ "${#SKIP_SKILLS[@]}" -eq 0 ]; then
    return 1
  fi
  for skill in "${SKIP_SKILLS[@]}"; do
    if [ "$skill" = "$candidate" ]; then
      return 0
    fi
  done
  return 1
}

add_skip_skill() {
  local candidate="$1" available=""
  if is_skipped_skill "$candidate"; then
    return 0
  fi
  if [ "$candidate" = "tenacior" ]; then
    die "the 'tenacior' skill cannot be skipped; it is required for the pack to function
       remove 'tenacior' from --skip and re-run the installer"
  fi
  if ! repo_has_skill "$candidate"; then
    if [ "${#REPO_SKILLS[@]}" -gt 0 ]; then
      available="$(join "${REPO_SKILLS[@]}")"
    else
      available="none found in the repo"
    fi
    die "unknown skill '$candidate' in --skip
       available skills: $available
       check the spelling, or run ./install.sh --help for usage"
  fi
  SKIP_SKILLS+=("$candidate")
}

process_skip_value() {
  local raw="$1" rest item added
  rest="$raw"
  added=0
  while :; do
    case "$rest" in
      *,*)
        item="${rest%%,*}"
        rest="${rest#*,}"
        ;;
      *)
        item="$rest"
        rest=""
        ;;
    esac
    item="$(trim_whitespace "$item")"
    if [ -n "$item" ]; then
      add_skip_skill "$item"
      added=$((added + 1))
    fi
    if [ -z "$rest" ]; then
      break
    fi
  done
  if [ "$added" -eq 0 ]; then
    die "--skip requires a comma-separated list of skill names, for example: --skip math,review"
  fi
}

if [ "${#SKIP_VALUES[@]}" -gt 0 ]; then
  for skip_raw in "${SKIP_VALUES[@]}"; do
    process_skip_value "$skip_raw"
  done
fi

if [ "$TARGET_SET" -eq 1 ]; then
  TARGET_ROOT="$RAW_TARGET"
else
  TARGET_ROOT="$(default_target)" || die "cannot resolve the default target for $AGENT_LABEL; set HOME (and CLAUDE_CONFIG_DIR, PI_CODING_AGENT_DIR, HERMES_HOME, OPENCODE_CONFIG_DIR, XDG_CONFIG_HOME, CODEX_HOME, or GEMINI_CLI_HOME when applicable) or pass the target root after the agent"
fi

if [ -z "$TARGET_ROOT" ]; then
  die "target root is empty; pass a directory after the agent, or leave it off to use the default for $AGENT_LABEL"
fi
case "$TARGET_ROOT" in
  -*) die "target root '$TARGET_ROOT' starts with '-', which looks like an option; pass a real directory path" ;;
esac
trim_trailing_slashes "$TARGET_ROOT"
TARGET_ROOT="$TRIMMED_PATH"
if [ -z "$TARGET_ROOT" ]; then
  die "refusing to use the filesystem root as the target root; pass a real directory like ~/.config/devin, ~/.claude, ~/.pi/agent, ~/.hermes, ~/.config/opencode, ~/.codex, or ~/.gemini"
fi

if [ -n "$SKILLS_HOME_PATH" ]; then
  if [ -z "${HOME:-}" ]; then
    die "cannot resolve the $SKILLS_HOME_AGENT skills directory; $SKILLS_HOME_AGENT reads user skills from ~/$SKILLS_HOME_PATH, so set HOME$SKILLS_HOME_NOTE"
  fi
  TARGET_SKILLS="$HOME/$SKILLS_HOME_PATH"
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
  INSTALL_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/tenacior-pi.XXXXXX")" || die "could not create a temporary directory for the Pi APPEND_SYSTEM.md update"
  local work="$INSTALL_TMP_DIR/APPEND_SYSTEM.md"
  {
    printf '%s\n' "$PI_APPEND_HEADER"
    cat "$LOCAL_SRC"
  } > "$work" || die "could not prepare the updated $append_md"
  replace_file "$work" "$append_md"
  echo "  APPEND_SYSTEM.md  written (local profile, $(wc -c < "$append_md") bytes)"
}

warn_override() {
  local reader="$1"
  if [ -f "$TARGET_ROOT/AGENTS.override.md" ]; then
    >&2 echo "warning: $TARGET_ROOT/AGENTS.override.md exists; $reader reads it instead of AGENTS.md in that directory"
  fi
}

marker_exact_line_count() {
  local file="$1"
  local marker="$2"
  awk -v marker="$marker" '
    { line = $0; sub(/\r$/, "", line); if (line == marker) count++ }
    END { print count + 0 }
  ' "$file"
}

# Sets BLOCK_START_COUNT, BLOCK_END_COUNT, BLOCK_START_LINE, BLOCK_END_LINE.
check_block_markers() {
  local file="$1"
  local start_marker="$2"
  local end_marker="$3"
  local display="$4"
  local label="$5"
  local require_own_lines="$6"

  BLOCK_START_COUNT="$(grep -cF -- "$start_marker" "$file" || true)"
  BLOCK_END_COUNT="$(grep -cF -- "$end_marker" "$file" || true)"
  BLOCK_START_LINE=""
  BLOCK_END_LINE=""

  if [ "$BLOCK_START_COUNT" -gt 1 ] || [ "$BLOCK_END_COUNT" -gt 1 ]; then
    die "$display has multiple Tenacior $label markers; keep one block and re-run the installer"
  fi
  if [ "$BLOCK_START_COUNT" -eq 1 ] && [ "$BLOCK_END_COUNT" -eq 0 ]; then
    die "$display has a Tenacior $label start marker but no end marker; fix or remove the block and re-run the installer"
  fi
  if [ "$BLOCK_END_COUNT" -eq 1 ] && [ "$BLOCK_START_COUNT" -eq 0 ]; then
    die "$display has a Tenacior $label end marker but no start marker; fix or remove the block and re-run the installer"
  fi
  if [ "$BLOCK_START_COUNT" -eq 0 ]; then
    return 0
  fi

  BLOCK_START_LINE="$(grep -nF -- "$start_marker" "$file" | head -n 1 | cut -d: -f1)"
  BLOCK_END_LINE="$(grep -nF -- "$end_marker" "$file" | head -n 1 | cut -d: -f1)"
  if [ "$BLOCK_END_LINE" -lt "$BLOCK_START_LINE" ]; then
    die "$display has a Tenacior $label end marker before the start marker; fix or remove the block and re-run the installer"
  fi
  if [ "$require_own_lines" -eq 1 ]; then
    if [ "$(marker_exact_line_count "$file" "$start_marker")" -ne 1 ]; then
      die "$display has a Tenacior $label start marker that is not on its own line; fix the block and re-run the installer"
    fi
    if [ "$(marker_exact_line_count "$file" "$end_marker")" -ne 1 ]; then
      die "$display has a Tenacior $label end marker that is not on its own line; fix the block and re-run the installer"
    fi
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

  if [ ! -r "$source" ]; then
    die "could not read $source (check permissions)"
  fi

  check_block_markers "$input" "$start_marker" "$end_marker" "$display" "$label" 0
  if [ "$BLOCK_START_COUNT" -eq 1 ]; then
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

update_block_file() {
  local file="$1"
  local agent_name="$2"
  local tmp_label="$3"
  local display="$4"

  INSTALL_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/tenacior-$tmp_label.XXXXXX")" || die "could not create a temporary directory for the $agent_name $display update"
  local work="$INSTALL_TMP_DIR/$display"
  local next="$work.next"
  local protocol_action local_action=""
  if [ -f "$file" ]; then
    cp "$file" "$work" || die "could not copy $file into a temporary file"
  else
    : > "$work" || die "could not prepare a temporary file for $file"
  fi

  upsert_block "$work" "$next" "$PROTOCOL_START" "$PROTOCOL_END" "$AGENTS_SRC" "protocol" "$file"
  protocol_action="$BLOCK_ACTION"
  mv "$next" "$work" || die "could not prepare the updated $file"

  if [ -f "$LOCAL_SRC" ]; then
    if [ ! -r "$LOCAL_SRC" ]; then
      die "could not read $LOCAL_SRC (check permissions)"
    fi
    upsert_block "$work" "$next" "$LOCAL_START" "$LOCAL_END" "$LOCAL_SRC" "local profile" "$file"
    local_action="$BLOCK_ACTION"
    mv "$next" "$work" || die "could not prepare the updated $file"
  fi

  replace_file "$work" "$file"
  echo "  $display  Tenacior protocol block $protocol_action"
  if [ -n "$local_action" ]; then
    echo "  $display  local profile block $local_action"
  else
    echo "  AGENTS.local.md  not present in repo; any existing local profile block in $display is left untouched"
  fi
}

install_hermes_soul() {
  local soul_md="$TARGET_ROOT/SOUL.md"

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

  update_block_file "$soul_md" "Hermes" "hermes" "SOUL.md"
}

install_instruction_blocks() {
  local file="$1"
  local agent_name="$2"
  local tmp_label="$3"
  local display
  display="$(basename "$file")"

  if [ -d "$file" ]; then
    die "$file is a directory; $agent_name expects $display to be a file, so the Tenacior protocol was not installed; move or remove it and re-run the installer"
  fi
  if [ -e "$file" ] && [ ! -f "$file" ]; then
    die "$file exists but is not a regular file; $agent_name expects $display to be a file, so the Tenacior protocol was not installed; replace it with a file and re-run the installer"
  fi
  if [ -f "$file" ] && [ ! -r "$file" ]; then
    die "could not read $file (check permissions)"
  fi

  update_block_file "$file" "$agent_name" "$tmp_label" "$display"
}

if [ -n "$BLOCK_MODE" ]; then
  if [ "$BLOCK_MODE" = "hermes" ]; then
    install_hermes_soul
  else
    install_instruction_blocks "$TARGET_ROOT/$BLOCK_TARGET_NAME" "$BLOCK_AGENT_NAME" "$BLOCK_MODE"
  fi
  if [ -n "$OVERRIDE_WARNING_AGENT" ]; then
    warn_override "$OVERRIDE_WARNING_AGENT"
  fi
elif [ "$PI_APPEND_PROFILE" -eq 1 ]; then
  install_pi_local
  if [ -n "$OVERRIDE_WARNING_AGENT" ]; then
    warn_override "$OVERRIDE_WARNING_AGENT"
  fi
elif [ -f "$LOCAL_SRC" ]; then
  cp "$LOCAL_SRC" "$TARGET_ROOT/AGENTS.local.md" || die "could not write $TARGET_ROOT/AGENTS.local.md (check permissions, or a read-only flag on the target file)"
  echo "  AGENTS.local.md  written ($(wc -c < "$TARGET_ROOT/AGENTS.local.md") bytes)"
else
  echo "  AGENTS.local.md  not present in repo; any existing local profile at the target is left untouched"
fi

install_claude_shim() {
  local claude_md="$TARGET_ROOT/CLAUDE.md"
  if [ -f "$claude_md" ]; then
    if [ ! -r "$claude_md" ]; then
      die "could not read $claude_md (check permissions)"
    fi
    check_block_markers "$claude_md" "$PROTOCOL_START" "$PROTOCOL_END" "$claude_md" "protocol" 1
    if [ "$BLOCK_START_COUNT" -eq 1 ]; then
      echo "  CLAUDE.md  import block already present"
      return 0
    fi
    if [ -s "$claude_md" ]; then
      printf '\n' >> "$claude_md" || die "could not write $claude_md (check permissions, or a read-only flag on the target file)"
    fi
  else
    : > "$claude_md" || die "could not write $claude_md (check permissions, or whether a directory exists at that path)"
  fi
  {
    echo "$PROTOCOL_START"
    echo "@AGENTS.md"
    echo "@AGENTS.local.md"
    echo "$PROTOCOL_END"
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

pruned=()
if [ -f "$MANIFEST" ]; then
  while IFS= read -r name || [ -n "$name" ]; do
    case "$name" in
      "" | */* | . | ..) continue ;;
    esac
    if is_skipped_skill "$name"; then
      if [ -d "$TARGET_SKILLS/$name" ]; then
        rm -rf "${TARGET_SKILLS:?}/$name"
      fi
      continue
    fi
    if [ -d "$TARGET_SKILLS/$name" ] && { [ ! -d "$REPO_ROOT/$name" ] || [ ! -f "$REPO_ROOT/$name/SKILL.md" ]; }; then
      rm -rf "${TARGET_SKILLS:?}/$name"
      pruned+=("$name")
    fi
  done < "$MANIFEST"
fi

installed=()
updated=()
if [ "${#REPO_SKILLS[@]}" -gt 0 ]; then
  for name in "${REPO_SKILLS[@]}"; do
    if is_skipped_skill "$name"; then
      continue
    fi
    if [ -d "$TARGET_SKILLS/$name" ]; then
      rm -rf "${TARGET_SKILLS:?}/$name"
      updated+=("$name")
    else
      installed+=("$name")
    fi
    cp -a "$REPO_ROOT/$name" "$TARGET_SKILLS/$name" || die "could not install skill '$name' into $TARGET_SKILLS (check what exists at the target path and its permissions)"
  done
fi

: > "$MANIFEST" || die "could not write manifest file: $MANIFEST (check permissions)"
if [ "${#REPO_SKILLS[@]}" -gt 0 ]; then
  for name in "${REPO_SKILLS[@]}"; do
    if is_skipped_skill "$name"; then
      continue
    fi
    echo "$name" >> "$MANIFEST"
  done
fi

if [ -f "$OLD_MANIFEST" ]; then
  rm -f "$OLD_MANIFEST" || die "could not remove the old skill manifest at $OLD_MANIFEST (check permissions in $TARGET_SKILLS)"
fi

if [ "${#REPO_SKILLS[@]}" -eq 0 ]; then
  echo "  skills     none found in the repo (no top-level directory contains a SKILL.md)"
else
  if [ "${#SKIP_SKILLS[@]}" -gt 0 ]; then
    echo "  skills     ${#REPO_SKILLS[@]} in repo: ${#installed[@]} installed, ${#updated[@]} updated, ${#pruned[@]} pruned, ${#SKIP_SKILLS[@]} skipped"
  else
    echo "  skills     ${#REPO_SKILLS[@]} in repo: ${#installed[@]} installed, ${#updated[@]} updated, ${#pruned[@]} pruned"
  fi
fi
if [ "${#installed[@]}" -gt 0 ]; then
  echo "             installed: $(join "${installed[@]}")"
fi
if [ "${#pruned[@]}" -gt 0 ]; then
  echo "             pruned: $(join "${pruned[@]}")"
fi
if [ "${#SKIP_SKILLS[@]}" -gt 0 ]; then
  echo "             skipped: $(join "${SKIP_SKILLS[@]}")"
fi
