#!/bin/bash
# Start the exact device used by xcodebuild and wait for system services.
set -euo pipefail
name=${1:?Pass the simulator name}
runtime="com.apple.CoreSimulator.SimRuntime.iOS-27-2"
device=$(xcrun simctl list devices available --json | jq -er \
  --arg runtime "$runtime" --arg name "$name" \
  'first(.devices[$runtime][] | select(.name == $name) | .udid)')
echo "Testing on $name ($device)"
log=$(mktemp)
trap 'rm -f "$log"' EXIT

for attempt in 1 2; do
  xcrun simctl bootstatus "$device" -b
  if xcodebuild test -scheme AgeAssuranceKit \
    -destination "platform=iOS Simulator,id=$device" \
    -parallel-testing-enabled NO -quiet 2>&1 | tee "$log"; then
    exit 0
  fi

  # Retry only the pre-connection hang, never a failed test.
  if [[ "$attempt" == 2 ]] || ! grep -Fq 'The test runner hung before establishing connection' "$log" ||
    grep -Eiq 'Failing tests:|Test case .*failed|[1-9][0-9]* failures?' "$log"; then
    exit 1
  fi
  echo "::warning::XCTest could not connect. Restarting $name once."
  xcrun simctl shutdown "$device"
done
