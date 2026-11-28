#!/bin/bash
# Prints the next semantic version (X.Y.Z) based on Conventional Commits since the last v* tag.
# Prints nothing when no commit warrants a release (only chore/docs/ci/test/refactor/style).
#   feat!: / fix!: / "BREAKING CHANGE" -> major
#   feat:                              -> minor
#   fix: / perf:                       -> patch
set -euo pipefail
cd "$(dirname "$0")/.."

LAST=$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' 2>/dev/null || true)
if [[ -z "$LAST" ]]; then
    RANGE=HEAD
    LAST=v0.0.0
else
    RANGE="$LAST..HEAD"
fi

LOG=$(git log "$RANGE" --format='%s%n%b%n--END--')
BUMP=""
if grep -Eq '^[a-z]+(\([^)]*\))?!:|^BREAKING[ -]CHANGE' <<<"$LOG"; then
    BUMP=major
elif grep -Eq '^feat(\([^)]*\))?:' <<<"$LOG"; then
    BUMP=minor
elif grep -Eq '^(fix|perf)(\([^)]*\))?:' <<<"$LOG"; then
    BUMP=patch
fi
[[ -z "$BUMP" ]] && exit 0

IFS=. read -r MA MI PA <<<"${LAST#v}"
case $BUMP in
    major) echo "$((MA + 1)).0.0" ;;
    minor) echo "$MA.$((MI + 1)).0" ;;
    patch) echo "$MA.$MI.$((PA + 1))" ;;
esac
