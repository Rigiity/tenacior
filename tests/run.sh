#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/tenacior-tests.XXXXXX")"
trap 'rm -rf "$TMP_ROOT"' EXIT
FAKE_HOME="$TMP_ROOT/home"
mkdir -p "$FAKE_HOME"
unset CLAUDE_CONFIG_DIR || true
unset PI_CODING_AGENT_DIR || true
cd "$TMP_ROOT"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

pass() {
  echo "ok: $*"
}

assert_file() {
  [ -f "$1" ] || fail "missing file: $1"
}

assert_no_file() {
  [ ! -e "$1" ] || fail "unexpected file: $1"
}

assert_contains() {
  [ -f "$1" ] || fail "missing file: $1"
  grep -qF -- "$2" "$1" || fail "$1 does not contain: $2"
}

assert_not_contains() {
  [ -f "$1" ] || fail "missing file: $1"
  ! grep -qF -- "$2" "$1" || fail "$1 unexpectedly contains: $2"
}

assert_line_count() {
  [ -f "$1" ] || fail "missing file: $1"
  local count
  count="$(grep -cF -- "$2" "$1" || true)"
  [ -n "$count" ] || fail "could not count lines in $1"
  [ "$count" -eq "$3" ] || fail "$1 has $count lines matching '$2', expected $3"
}

make_repo_copy() {
  local dest="$1"
  mkdir -p "$dest"
  cp -a "$REPO_ROOT/install.sh" "$dest/install.sh"
  cp -a "$REPO_ROOT/protocol" "$dest/protocol"
  rm -f "$dest/protocol/AGENTS.local.md"
  cp -a "$REPO_ROOT/tests" "$dest/tests"
  local d
  for d in "$REPO_ROOT"/*/; do
    if [ -f "$d/SKILL.md" ]; then
      cp -a "$d" "$dest/"
    fi
  done
}

add_local_profile() {
  local repo="$1" text="$2"
  printf '%s\n' "$text" > "$repo/protocol/AGENTS.local.md"
}

run_install() {
  local repo="$1"
  shift
  local out status
  set +e
  out="$(HOME="$FAKE_HOME" "$repo/install.sh" "$@" 2>&1)"
  status=$?
  set -e
  LAST_OUTPUT="$out"
  LAST_STATUS="$status"
}

run_install "$REPO_ROOT" --help
[ "$LAST_STATUS" -eq 0 ] || fail "--help exited $LAST_STATUS"
grep -qF "Usage: install.sh" <<< "$LAST_OUTPUT" || fail "help missing usage"
grep -qF "devin" <<< "$LAST_OUTPUT" || fail "help missing devin"
grep -qF "claude" <<< "$LAST_OUTPUT" || fail "help missing claude"
grep -qF "Pi coding agent" <<< "$LAST_OUTPUT" || fail "help missing pi"
pass "help"

run_install "$REPO_ROOT"
[ "$LAST_STATUS" -ne 0 ] || fail "no agent should fail"
grep -qF "no agent specified" <<< "$LAST_OUTPUT" || fail "no-agent error missing"
pass "missing agent"

run_install "$REPO_ROOT" nope
[ "$LAST_STATUS" -ne 0 ] || fail "unknown agent should fail"
grep -qF "unknown agent 'nope'" <<< "$LAST_OUTPUT" || fail "unknown-agent error missing"
pass "unknown agent"

run_install "$REPO_ROOT" devin "$TMP_ROOT/extra-target" extra
[ "$LAST_STATUS" -ne 0 ] || fail "extra args should fail"
grep -qF "at most two" <<< "$LAST_OUTPUT" || fail "extra-args error missing"
assert_no_file "$TMP_ROOT/extra-target"
pass "extra arguments"

run_install "$REPO_ROOT" devin --weird
[ "$LAST_STATUS" -ne 0 ] || fail "dash target should fail"
grep -qF "starts with '-'" <<< "$LAST_OUTPUT" || fail "dash target error missing"
assert_no_file "$TMP_ROOT/--weird"
pass "dash-prefixed target"

copy="$TMP_ROOT/repo-devin"
make_repo_copy "$copy"
devin="$TMP_ROOT/devin"
run_install "$copy" devin "$devin"
[ "$LAST_STATUS" -eq 0 ] || fail "devin install exited $LAST_STATUS: $LAST_OUTPUT"
grep -qF "agent:  Devin" <<< "$LAST_OUTPUT" || fail "devin banner missing"
assert_file "$devin/AGENTS.md"
assert_no_file "$devin/AGENTS.local.md"
assert_file "$devin/skills/tenacior/SKILL.md"
assert_file "$devin/skills/steps/SKILL.md"
assert_no_file "$devin/skills/rigiity"
assert_no_file "$devin/skills/tests"
assert_no_file "$devin/skills/protocol"
assert_file "$devin/skills/.tenacior-managed"
assert_contains "$devin/skills/.tenacior-managed" "tenacior"
assert_contains "$devin/skills/.tenacior-managed" "steps"
assert_not_contains "$devin/skills/.tenacior-managed" "rigiity"
assert_no_file "$devin/CLAUDE.md"
cmp -s "$copy/protocol/AGENTS.md" "$devin/AGENTS.md" || fail "devin AGENTS.md mismatch"
pass "devin fresh install"

copy="$TMP_ROOT/repo-devin-profile"
make_repo_copy "$copy"
add_local_profile "$copy" "unique local profile marker"
devin_profile="$TMP_ROOT/devin-profile"
run_install "$copy" devin "$devin_profile"
[ "$LAST_STATUS" -eq 0 ] || fail "devin profile install exited $LAST_STATUS"
assert_contains "$devin_profile/AGENTS.local.md" "unique local profile marker"
pass "devin copies local profile"

copy="$TMP_ROOT/repo-claude"
make_repo_copy "$copy"
add_local_profile "$copy" "unique claude profile marker"
claude="$TMP_ROOT/claude"
run_install "$copy" claude "$claude"
[ "$LAST_STATUS" -eq 0 ] || fail "claude install exited $LAST_STATUS: $LAST_OUTPUT"
grep -qF "agent:  Claude Code" <<< "$LAST_OUTPUT" || fail "claude banner missing"
assert_file "$claude/AGENTS.md"
assert_contains "$claude/AGENTS.local.md" "unique claude profile marker"
assert_file "$claude/skills/tenacior/SKILL.md"
assert_file "$claude/skills/.tenacior-managed"
assert_file "$claude/CLAUDE.md"
assert_contains "$claude/CLAUDE.md" "<!-- tenacior:start -->"
assert_contains "$claude/CLAUDE.md" "@AGENTS.md"
assert_contains "$claude/CLAUDE.md" "@AGENTS.local.md"
assert_contains "$claude/CLAUDE.md" "<!-- tenacior:end -->"
cmp -s "$copy/protocol/AGENTS.md" "$claude/AGENTS.md" || fail "claude AGENTS.md mismatch"
pass "claude fresh install"

existing="$TMP_ROOT/claude-existing"
mkdir -p "$existing"
printf '# My rules\n\nBe nice.\n' > "$existing/CLAUDE.md"
run_install "$copy" claude "$existing"
[ "$LAST_STATUS" -eq 0 ] || fail "claude existing install exited $LAST_STATUS"
assert_contains "$existing/CLAUDE.md" "# My rules"
assert_contains "$existing/CLAUDE.md" "Be nice."
assert_contains "$existing/CLAUDE.md" "@AGENTS.md"
assert_line_count "$existing/CLAUDE.md" "<!-- tenacior:start -->" 1
rules_line="$(grep -nF '# My rules' "$existing/CLAUDE.md" | cut -d: -f1)"
block_line="$(grep -nF '<!-- tenacior:start -->' "$existing/CLAUDE.md" | cut -d: -f1)"
[ "$rules_line" -lt "$block_line" ] || fail "CLAUDE.md block was not appended after existing content"
run_install "$copy" claude "$existing"
[ "$LAST_STATUS" -eq 0 ] || fail "claude second install exited $LAST_STATUS"
assert_line_count "$existing/CLAUDE.md" "<!-- tenacior:start -->" 1
assert_line_count "$existing/CLAUDE.md" "@AGENTS.md" 1
assert_contains "$existing/CLAUDE.md" "# My rules"
pass "claude preserves existing CLAUDE.md and is idempotent"

orphan="$TMP_ROOT/claude-orphan"
mkdir -p "$orphan"
printf '<!-- tenacior:start -->\n' > "$orphan/CLAUDE.md"
run_install "$copy" claude "$orphan"
[ "$LAST_STATUS" -ne 0 ] || fail "orphan start marker should fail"
grep -qF "start marker but no end marker" <<< "$LAST_OUTPUT" || fail "orphan start error missing"
assert_not_contains "$orphan/CLAUDE.md" "@AGENTS.md"
printf '<!-- tenacior:end -->\n' > "$orphan/CLAUDE.md"
run_install "$copy" claude "$orphan"
[ "$LAST_STATUS" -ne 0 ] || fail "orphan end marker should fail"
grep -qF "end marker but no start marker" <<< "$LAST_OUTPUT" || fail "orphan end error missing"
pass "claude orphan marker errors"

dir_target="$TMP_ROOT/claude-md-dir"
mkdir -p "$dir_target/CLAUDE.md"
run_install "$copy" claude "$dir_target"
[ "$LAST_STATUS" -ne 0 ] || fail "CLAUDE.md directory should fail"
grep -qF "could not write" <<< "$LAST_OUTPUT" || fail "CLAUDE.md directory error missing"
pass "CLAUDE.md directory error"

copy="$TMP_ROOT/repo-pi"
make_repo_copy "$copy"
pi_target="$TMP_ROOT/pi"
run_install "$copy" pi "$pi_target"
[ "$LAST_STATUS" -eq 0 ] || fail "pi install exited $LAST_STATUS: $LAST_OUTPUT"
grep -qF "agent:  Pi" <<< "$LAST_OUTPUT" || fail "pi banner missing"
grep -qF "not present in repo; any existing APPEND_SYSTEM.md at the target is left untouched" <<< "$LAST_OUTPUT" || fail "pi missing-local message"
assert_file "$pi_target/AGENTS.md"
assert_no_file "$pi_target/AGENTS.local.md"
assert_no_file "$pi_target/APPEND_SYSTEM.md"
assert_file "$pi_target/skills/tenacior/SKILL.md"
assert_file "$pi_target/skills/.tenacior-managed"
assert_no_file "$pi_target/CLAUDE.md"
assert_no_file "$pi_target/AGENTS.override.md"
cmp -s "$copy/protocol/AGENTS.md" "$pi_target/AGENTS.md" || fail "pi AGENTS.md mismatch"
pass "pi fresh install"

copy="$TMP_ROOT/repo-pi-profile"
make_repo_copy "$copy"
add_local_profile "$copy" "unique pi profile marker"
pi_profile="$TMP_ROOT/pi-profile"
run_install "$copy" pi "$pi_profile"
[ "$LAST_STATUS" -eq 0 ] || fail "pi profile install exited $LAST_STATUS: $LAST_OUTPUT"
assert_file "$pi_profile/AGENTS.md"
assert_not_contains "$pi_profile/AGENTS.md" "unique pi profile marker"
assert_no_file "$pi_profile/AGENTS.local.md"
assert_file "$pi_profile/APPEND_SYSTEM.md"
assert_contains "$pi_profile/APPEND_SYSTEM.md" "<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->"
assert_contains "$pi_profile/APPEND_SYSTEM.md" "unique pi profile marker"
assert_line_count "$pi_profile/APPEND_SYSTEM.md" "<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->" 1
grep -qF "APPEND_SYSTEM.md  written (local profile," <<< "$LAST_OUTPUT" || fail "pi profile written message missing"
cmp -s "$copy/protocol/AGENTS.md" "$pi_profile/AGENTS.md" || fail "pi AGENTS.md should stay protocol-only"
run_install "$copy" pi "$pi_profile"
[ "$LAST_STATUS" -eq 0 ] || fail "pi second install exited $LAST_STATUS"
assert_line_count "$pi_profile/APPEND_SYSTEM.md" "<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->" 1
assert_line_count "$pi_profile/APPEND_SYSTEM.md" "unique pi profile marker" 1
pass "pi writes local profile to APPEND_SYSTEM.md"

pi_foreign="$TMP_ROOT/pi-foreign"
mkdir -p "$pi_foreign"
printf 'my own system instructions\n' > "$pi_foreign/APPEND_SYSTEM.md"
run_install "$copy" pi "$pi_foreign"
[ "$LAST_STATUS" -eq 0 ] || fail "pi foreign APPEND_SYSTEM.md exited $LAST_STATUS"
grep -qF "already exists and is not managed by Tenacior" <<< "$LAST_OUTPUT" || fail "pi foreign warning missing"
assert_contains "$pi_foreign/APPEND_SYSTEM.md" "my own system instructions"
assert_not_contains "$pi_foreign/APPEND_SYSTEM.md" "unique pi profile marker"
assert_not_contains "$pi_foreign/APPEND_SYSTEM.md" "<!-- Managed by the Tenacior installer."
assert_file "$pi_foreign/AGENTS.md"
pass "pi preserves foreign APPEND_SYSTEM.md"

pi_dir="$TMP_ROOT/pi-append-dir"
mkdir -p "$pi_dir/APPEND_SYSTEM.md"
run_install "$copy" pi "$pi_dir"
[ "$LAST_STATUS" -eq 0 ] || fail "pi APPEND_SYSTEM.md directory exited $LAST_STATUS"
grep -qF "is a directory; the local profile was not installed" <<< "$LAST_OUTPUT" || fail "pi directory warning missing"
assert_file "$pi_dir/AGENTS.md"
pass "pi APPEND_SYSTEM.md directory warning"

pi_override="$TMP_ROOT/pi-override"
mkdir -p "$pi_override"
printf 'my override\n' > "$pi_override/AGENTS.override.md"
run_install "$copy" pi "$pi_override"
[ "$LAST_STATUS" -eq 0 ] || fail "pi override exited $LAST_STATUS"
grep -qF "AGENTS.override.md exists; Pi reads it instead of AGENTS.md" <<< "$LAST_OUTPUT" || fail "pi override warning missing"
assert_contains "$pi_override/AGENTS.override.md" "my override"
assert_file "$pi_override/AGENTS.md"
pass "pi AGENTS.override.md warning"

copy_pi_nolocal="$TMP_ROOT/repo-pi-nolocal"
make_repo_copy "$copy_pi_nolocal"
pi_nolocal="$TMP_ROOT/pi-nolocal"
mkdir -p "$pi_nolocal"
printf 'keep me\n' > "$pi_nolocal/APPEND_SYSTEM.md"
cp "$pi_nolocal/APPEND_SYSTEM.md" "$TMP_ROOT/pi-keep-expected"
run_install "$copy_pi_nolocal" pi "$pi_nolocal"
[ "$LAST_STATUS" -eq 0 ] || fail "pi missing-local install exited $LAST_STATUS"
grep -qF "not present in repo; any existing APPEND_SYSTEM.md at the target is left untouched" <<< "$LAST_OUTPUT" || fail "pi missing-local message"
cmp -s "$TMP_ROOT/pi-keep-expected" "$pi_nolocal/APPEND_SYSTEM.md" || fail "pi target APPEND_SYSTEM.md was modified"
assert_file "$pi_nolocal/AGENTS.md"
cmp -s "$copy_pi_nolocal/protocol/AGENTS.md" "$pi_nolocal/AGENTS.md" || fail "pi missing-local AGENTS.md mismatch"
pass "pi missing local profile leaves APPEND_SYSTEM.md untouched"

copy_nolocal="$TMP_ROOT/repo-nolocal"
make_repo_copy "$copy_nolocal"
for agent in devin claude; do
  target="$TMP_ROOT/nolocal-$agent"
  mkdir -p "$target"
  printf 'keep me\n' > "$target/AGENTS.local.md"
  cp "$target/AGENTS.local.md" "$TMP_ROOT/keep-expected-$agent"
  run_install "$copy_nolocal" "$agent" "$target"
  [ "$LAST_STATUS" -eq 0 ] || fail "$agent missing-local install exited $LAST_STATUS"
  grep -qF "existing local profile at the target is left untouched" <<< "$LAST_OUTPUT" || fail "$agent missing-local message"
  cmp -s "$TMP_ROOT/keep-expected-$agent" "$target/AGENTS.local.md" || fail "$agent target local profile was modified"
done
pass "missing local profile leaves target untouched"

copy_plain="$TMP_ROOT/repo-plain"
make_repo_copy "$copy_plain"
for agent in devin claude pi; do
  target="$TMP_ROOT/prune-$agent"
  mkdir -p "$target/skills/rigiity" "$target/skills/stale-skill" "$target/skills/user-skill"
  touch "$target/skills/rigiity/SKILL.md" "$target/skills/stale-skill/SKILL.md" "$target/skills/user-skill/SKILL.md"
  printf 'rigiity\nstale-skill\n' > "$target/skills/.tenacior-managed"
  run_install "$copy_plain" "$agent" "$target"
  [ "$LAST_STATUS" -eq 0 ] || fail "$agent prune install exited $LAST_STATUS"
  assert_no_file "$target/skills/rigiity"
  assert_no_file "$target/skills/stale-skill"
  assert_file "$target/skills/user-skill/SKILL.md"
done
pass "stale skill pruning keeps user skills"

for agent in devin claude pi; do
  target="$TMP_ROOT/migrate-$agent"
  mkdir -p "$target/skills/rigiity"
  touch "$target/skills/rigiity/SKILL.md"
  printf 'rigiity\n' > "$target/skills/.rigiity-managed"
  run_install "$copy_plain" "$agent" "$target"
  [ "$LAST_STATUS" -eq 0 ] || fail "$agent migration install exited $LAST_STATUS"
  assert_no_file "$target/skills/.rigiity-managed"
  assert_file "$target/skills/.tenacior-managed"
  assert_no_file "$target/skills/rigiity"
  assert_file "$target/skills/tenacior/SKILL.md"
done
pass "old manifest migration"

fakehome="$TMP_ROOT/default-home"
mkdir -p "$fakehome"
set +e
out="$(HOME="$fakehome" "$copy_plain/install.sh" devin 2>&1)"
status=$?
set -e
[ "$status" -eq 0 ] || fail "devin default target exited $status: $out"
assert_file "$fakehome/.config/devin/AGENTS.md"

set +e
out="$(HOME="$fakehome" env -u CLAUDE_CONFIG_DIR "$copy_plain/install.sh" claude 2>&1)"
status=$?
set -e
[ "$status" -eq 0 ] || fail "claude default target exited $status: $out"
assert_file "$fakehome/.claude/CLAUDE.md"

claude_env="$TMP_ROOT/default-claude-env"
config_home="$TMP_ROOT/default-home-config"
mkdir -p "$config_home"
set +e
out="$(HOME="$config_home" CLAUDE_CONFIG_DIR="$claude_env" "$copy_plain/install.sh" claude 2>&1)"
status=$?
set -e
[ "$status" -eq 0 ] || fail "claude config dir target exited $status: $out"
assert_file "$claude_env/CLAUDE.md"
assert_no_file "$config_home/.claude/CLAUDE.md"

pi_home="$TMP_ROOT/pi-default-home"
mkdir -p "$pi_home"
set +e
out="$(HOME="$pi_home" env -u PI_CODING_AGENT_DIR "$copy_plain/install.sh" pi 2>&1)"
status=$?
set -e
[ "$status" -eq 0 ] || fail "pi default target exited $status: $out"
assert_file "$pi_home/.pi/agent/AGENTS.md"

pi_agent_dir="$TMP_ROOT/pi-agent-dir"
set +e
out="$(HOME="$pi_home" PI_CODING_AGENT_DIR="$pi_agent_dir" "$copy_plain/install.sh" pi 2>&1)"
status=$?
set -e
[ "$status" -eq 0 ] || fail "pi env target exited $status: $out"
assert_file "$pi_agent_dir/AGENTS.md"

pi_tilde_home="$TMP_ROOT/pi-tilde-home"
mkdir -p "$pi_tilde_home"
set +e
out="$(HOME="$pi_tilde_home" PI_CODING_AGENT_DIR="~/pi-tilde" "$copy_plain/install.sh" pi 2>&1)"
status=$?
set -e
[ "$status" -eq 0 ] || fail "pi tilde target exited $status: $out"
assert_file "$pi_tilde_home/pi-tilde/AGENTS.md"
assert_no_file "$pi_tilde_home/.pi/agent/AGENTS.md"
pass "default targets"

alias_target="$TMP_ROOT/alias"
run_install "$copy_plain" claude-code "$alias_target"
[ "$LAST_STATUS" -eq 0 ] || fail "claude-code alias exited $LAST_STATUS"
assert_file "$alias_target/CLAUDE.md"
assert_contains "$alias_target/CLAUDE.md" "@AGENTS.md"
pass "claude-code alias"

trim_target="$TMP_ROOT/trim"
run_install "$copy_plain" devin "$trim_target/"
[ "$LAST_STATUS" -eq 0 ] || fail "trailing slash exited $LAST_STATUS"
assert_file "$trim_target/AGENTS.md"
grep -qF "target: $trim_target" <<< "$LAST_OUTPUT" || fail "trailing slash not trimmed in output"
! grep -qF "target: $trim_target/" <<< "$LAST_OUTPUT" || fail "trailing slash remained in output"
pass "trailing slash trimming"

space_target="$TMP_ROOT/with space"
run_install "$copy_plain" devin "$space_target"
[ "$LAST_STATUS" -eq 0 ] || fail "path with spaces exited $LAST_STATUS"
assert_file "$space_target/AGENTS.md"
pass "target path with spaces"

copy_broken="$TMP_ROOT/repo-broken"
make_repo_copy "$copy_broken"
rm -f "$copy_broken/protocol/AGENTS.md"
run_install "$copy_broken" devin "$TMP_ROOT/broken-target"
[ "$LAST_STATUS" -ne 0 ] || fail "missing source should fail"
grep -qF "source file not found" <<< "$LAST_OUTPUT" || fail "missing source error missing"
grep -qF "protocol/AGENTS.md" <<< "$LAST_OUTPUT" || fail "missing source path missing from error"
assert_no_file "$TMP_ROOT/broken-target"
pass "missing source error"

echo "all installer tests passed"
