#!/usr/bin/env bash
# Formats the Swift file Claude just edited, so formatting never shows up in review.
#
# Always exits 0. A formatter that fails is not something Claude should stop and fix mid-edit:
# `just lint` is what gates a change.

set -uo pipefail

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

file=$(jq -r '.tool_input.file_path // empty')
[[ -n $file && -f $file ]] || exit 0

file=${file#"$PWD/"}

# Files outside the repo (edited via an absolute or ../ path) aren't governed by .swift-format.
case $file in
  /* | ../*) exit 0 ;;
esac

case $file in
  *.swift) swift format --in-place "$file" ;;
esac

exit 0
