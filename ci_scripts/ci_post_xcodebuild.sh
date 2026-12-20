#!/bin/bash

# Xcode Cloud post-xcodebuild hook. Writes the TestFlight "What to Test" notes
# for personal TestFlight builds (see ci_post_clone.sh for the opt-in variable).
# Xcode Cloud picks them up from TestFlight/WhatToTest.<locale>.txt.
#
# Notes are a nicety, so a failure here never fails the build.

set -uo pipefail

if [[ "${PERSONAL_TESTFLIGHT_BUILD:-}" != "1" || -z "${CI_TAG:-}" || ! -d "${CI_APP_STORE_SIGNED_APP_PATH:-}" ]]; then
  echo "Not a personal TestFlight archive; skipping the What to Test notes."
  exit 0
fi

write_notes() {
  cd "$CI_PRIMARY_REPOSITORY_PATH" || return 1
  # The clone can be shallow, and finding what's new takes the history back to
  # where this tag and the previous one meet.
  if [[ "$(git rev-parse --is-shallow-repository)" == "true" ]]; then
    git fetch --quiet --unshallow origin || return 1
  fi
  git fetch --quiet --force origin 'refs/tags/dave-testflight-*:refs/tags/dave-testflight-*' || return 1

  local notes
  notes=$(./buildscripts/testflight-notes.sh "$CI_TAG") || return 1
  mkdir -p TestFlight || return 1
  printf '%s\n' "$notes" > TestFlight/WhatToTest.en-US.txt || return 1
  cat TestFlight/WhatToTest.en-US.txt
}

write_notes || echo "warning: couldn't write the What to Test notes; continuing without them."
exit 0
