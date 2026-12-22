#!/bin/sh
# Xcode Cloud can't read .xcode-version, so stop the build if the workflow's Xcode doesn't match it.
set -eu

pinned_version=$(tr -d '[:space:]' < "$(dirname "$0")/../../.xcode-version")
current_version=$(xcodebuild -version | awk 'NR == 1 { print $2 }')

if [ "$current_version" != "$pinned_version" ]; then
    echo "error: This workflow uses Xcode $current_version, but .xcode-version pins $pinned_version. Change the Xcode version in the workflow's Environment settings, or update .xcode-version."
    exit 1
fi

echo "Xcode $current_version matches .xcode-version."
