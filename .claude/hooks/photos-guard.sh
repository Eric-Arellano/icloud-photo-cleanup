#!/usr/bin/env bash
# Guards Bash commands that reach the real Photos library outside the app, which AGENTS.md § Hard
# rules forbids unless asked:
#
# - denies scripting Photos (`osascript`), changing permissions (`tccutil`), and querying a
#   library's database (`sqlite3` on a `.photoslibrary`);
# - asks before a command that names ~/Pictures, a `.photoslibrary` or the app's container, because
#   settings.json's `Read` deny on those paths doesn't cover `cat` or `cp`;
# - asks before launching the built app without `--demo`, which would open the real library.
#
# The bundle ID below is the app's, and never changes. A tool name counts only in command
# position, so a commit message or a `grep` that mentions one passes. It matches the command's
# text, so it catches mistakes, not deliberate disguise: a path built from variables gets through.

set -uo pipefail

bundle_id='dev.icloud-photo-cleanup.PhotoCleanup'

command=$(jq -r '.tool_input.command // empty')

decide() {
  jq -n --arg decision "$1" --arg reason "$2" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: $decision,
      permissionDecisionReason: $reason
    }
  }'
  exit 0
}

# What may precede a command name: a line start or separator, then wrappers such as `sudo` or
# `xargs`, their flags, and variable assignments.
command_position='(^|[;&|({`!]|\$\()[[:space:]]*((sudo|env|command|exec|time|nohup|xargs|then|do|else|if|while|until)[[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+|-[^[:space:]]*[[:space:]]+)*'

invokes() {
  grep -qE "${command_position}([^[:space:];&|]*/)?$1([[:space:];&|)]|$)" <<<"$command"
}

mentions() {
  grep -qiE "$1" <<<"$command"
}

if invokes osascript && mentions '(^|[^[:alnum:]])photos([^[:alnum:]]|$)'; then
  decide deny 'Scripting Photos reaches the real library outside the app'
fi
if invokes tccutil; then
  decide deny 'tccutil changes privacy permissions, including the Photos grant'
fi
if invokes sqlite3 && mentions '\.photoslibrary'; then
  decide deny "Querying a Photos library's database reads the real library outside the app"
fi

# shellcheck disable=SC2016 # matches a literal `$HOME` in the command
if mentions '(~|\$HOME|\$\{HOME\}|/Users/[^/[:space:]]+)/Pictures'; then
  decide ask 'This names ~/Pictures, where the real Photos library lives'
fi
if mentions '\.photoslibrary'; then
  decide ask 'This names a Photos library'
fi
if mentions "Containers/${bundle_id//./\\.}"; then
  decide ask "This names the app's container, which holds data from the real library"
fi

# Checked a segment at a time, so `--demo` on one launch doesn't excuse another.
app="(PhotoCleanup\\.app|-a[[:space:]]+[\"']?PhotoCleanup([\"'[:space:]]|$)|-b[[:space:]]+[\"']?${bundle_id//./\\.})"
while IFS= read -r segment; do
  if grep -qE "^[[:space:]]*(sudo[[:space:]]+)?open[[:space:]]" <<<"$segment" &&
    grep -qE "$app" <<<"$segment"; then
    grep -qE -- '--args([[:space:]].*)?[[:space:]]--demo([[:space:]]|$)' <<<"$segment" ||
      decide ask 'Launching the app without --args --demo opens the real library'
  fi
  if grep -qE 'PhotoCleanup\.app/Contents/MacOS/' <<<"$segment"; then
    grep -qE -- '[[:space:]]--demo([[:space:]]|$)' <<<"$segment" ||
      decide ask 'Running the app without --demo opens the real library'
  fi
done < <(tr ';&|' '\n' <<<"$command")

exit 0
