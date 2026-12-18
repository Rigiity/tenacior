#!/usr/bin/env bash
# Tenacior protocols installer: copies the agent config into a coding agent's
# global config directory, replacing what is already there.
# Usage: install.sh [target-root]    (default: ~/.config/devin)

if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi

if [ "${BASH_SOURCE[0]}" != "$0" ]; then
  >&2 echo "error: install.sh must be executed, not sourced; sourcing would change your shell's options and could exit it"
  >&2 echo "       run it as: ./install.sh [target-root]"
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

if [ "$#" -gt 1 ]; then
  >&2 echo "error: got $# arguments, but this installer takes at most one: an optional target root directory"
  >&2 echo "       usage: install.sh [target-root]   (default: ~/.config/devin)"
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || die "could not resolve the installer's own directory; run it from the cloned agent-skills repo"

if [ "$#" -eq 1 ]; then
  TARGET_ROOT="$1"
else
  if [ -z "${HOME:-}" ]; then
    die "HOME is not set, so the default target ~/.config/devin cannot be resolved; pass the target root as the first argument"
  fi
  TARGET_ROOT="$HOME/.config/devin"
fi

if [ -z "$TARGET_ROOT" ]; then
  die "target root is empty; pass a directory as the first argument, or leave it off to use ~/.config/devin"
fi
while [ "${TARGET_ROOT%/}" != "$TARGET_ROOT" ]; do
  TARGET_ROOT="${TARGET_ROOT%/}"
done
if [ -z "$TARGET_ROOT" ]; then
  die "refusing to use the filesystem root as the target root; pass a real directory like ~/.config/devin"
fi

AGENTS_SRC="$REPO_ROOT/devin/AGENTS.md"
if [ ! -f "$AGENTS_SRC" ]; then
  die "source file not found: $AGENTS_SRC
       the repo must contain devin/AGENTS.md; re-clone the repo or restore the file"
fi

echo "Tenacior protocols installer"
echo "  repo:   $REPO_ROOT"
echo "  target: $TARGET_ROOT"
echo

mkdir -p "$TARGET_ROOT" || die "could not create target directory: $TARGET_ROOT (check permissions, or whether a file exists at that path)"

cp "$AGENTS_SRC" "$TARGET_ROOT/AGENTS.md" || die "could not write $TARGET_ROOT/AGENTS.md (check permissions, or a read-only flag on the target file)"
echo "  AGENTS.md  written ($(wc -c < "$TARGET_ROOT/AGENTS.md") bytes)"

LOCAL_SRC="$REPO_ROOT/devin/AGENTS.local.md"
if [ -f "$LOCAL_SRC" ]; then
  cp "$LOCAL_SRC" "$TARGET_ROOT/AGENTS.local.md" || die "could not write $TARGET_ROOT/AGENTS.local.md (check permissions, or a read-only flag on the target file)"
  echo "  AGENTS.local.md  written ($(wc -c < "$TARGET_ROOT/AGENTS.local.md") bytes)"
else
  echo "  AGENTS.local.md  not present in repo; any existing local profile at the target are left untouched"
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
