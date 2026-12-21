#!/usr/bin/env bash
set -euo pipefail

event=$1
ref_type=$2
base=$3
head=$4

common=(
  lib ext ragel tasks bin Gemfile Gemfile.lock Rakefile redcloth.gemspec .ruby-version
  .github/scripts/ci-changes.sh .github/workflows/changes.yml
)
source_tests=(spec test .rspec .gemtest)

case "$event:$ref_type" in
  workflow_dispatch:*|push:tag) range= ;;
  pull_request:*) range="$base...$head" ;;
  push:branch) range="$base..$head" ;;
  *) range= ;;
esac

report() {
  local name=$1
  shift
  local changed=true
  if [[ -n "$range" ]] && git diff --quiet "$range" -- "$@"; then
    changed=false
  fi
  printf '%s=%s\n' "$name" "$changed"
}

report tests "${common[@]}" "${source_tests[@]}" .github/workflows/tests.yml
report package "${common[@]}" "${source_tests[@]}" LICENSE.txt .github/scripts/release_gems.rb .github/workflows/package.yml
report native "${common[@]}" "${source_tests[@]}" .github/workflows/native.yml
report pages "${common[@]}" doc/site .github/workflows/pages.yml
