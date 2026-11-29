#!/usr/bin/env bash
# Feeds photos-guard.sh sample commands and checks each decision. `pass` means the hook stays
# silent and the normal permission flow decides.

# shellcheck disable=SC2016 # the sample commands are literal text, never expanded

set -uo pipefail

hook="$(dirname "$0")/photos-guard.sh"
failures=0

expect() {
  local want=$1 command=$2 got
  got=$(jq -n --arg command "$command" '{tool_input: {command: $command}}' | "$hook" |
    jq -r '.hookSpecificOutput.permissionDecision // empty')
  got=${got:-pass}
  if [[ $got != "$want" ]]; then
    echo "FAIL: expected $want, got $got: $command"
    failures=$((failures + 1))
  fi
}

# Scripting Photos, changing permissions, and reading the library's database.
expect deny "osascript -e 'tell application \"Photos\" to get name of every album'"
expect deny "osascript -l JavaScript -e 'Application(\"Photos\").mediaItems()'"
expect deny "echo hi && osascript -e 'tell application \"Photos\" to activate'"
expect deny "/usr/bin/osascript -e 'tell application id \"com.apple.Photos\" to quit'"
expect deny 'tccutil reset Photos'
expect deny 'sudo tccutil reset All dev.icloud-photo-cleanup.PhotoCleanup'
expect deny 'sqlite3 ~/Pictures/Photos\ Library.photoslibrary/database/Photos.sqlite .tables'
expect deny 'open build/PhotoCleanup.app; tccutil reset Photos'

# Paths that hold the real library or data from it.
expect ask 'ls ~/Pictures'
expect ask 'cat "$HOME/Pictures/Photos Library.photoslibrary/database/Photos.sqlite"'
expect ask 'cp -R /Users/someone/Pictures/Exports /tmp/'
expect ask 'find /Volumes/Backup/Old.photoslibrary -name "*.heic"'
expect ask 'ls ~/Library/Containers/dev.icloud-photo-cleanup.PhotoCleanup/Data'

# Launching the app on the real library.
expect ask 'open build/Debug/PhotoCleanup.app'
expect ask 'open -a PhotoCleanup'
expect ask 'open -b dev.icloud-photo-cleanup.PhotoCleanup'
expect ask 'open build/Debug/PhotoCleanup.app --demo'
expect ask 'build/Debug/PhotoCleanup.app/Contents/MacOS/PhotoCleanup'
expect ask 'open PhotoCleanup.app --args --demo && open PhotoCleanup.app'

# Commands that must pass untouched.
expect pass 'grep -rn "Photos" App Packages'
expect pass 'grep -rn osascript .claude/hooks'
expect pass 'git commit -m "Deny osascript that drives Photos"'
expect pass "osascript -e 'display notification \"Tests passed\"'"
expect pass 'open build/Debug/PhotoCleanup.app --args --demo'
expect pass 'open -n -W build/Debug/PhotoCleanup.app --args --demo'
expect pass 'build/Debug/PhotoCleanup.app/Contents/MacOS/PhotoCleanup --demo'
expect pass 'open PhotoCleanup.xcodeproj'
expect pass 'sqlite3 build/cache.sqlite .tables'
expect pass 'defaults read dev.icloud-photo-cleanup.PhotoCleanup'
expect pass 'just test'

if ((failures > 0)); then
  echo "$failures photos-guard case(s) failed"
  exit 1
fi
echo 'photos-guard: all cases pass'
