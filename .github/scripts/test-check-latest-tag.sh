#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "$0")" && pwd)"
helper="$script_dir/check-latest-tag.sh"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

cd "$tmp_dir"
git init --quiet --initial-branch=dev
git config user.name 'Workflow test'
git config user.email 'workflow-test@example.invalid'

# Simulate an older PHP branch commit that is later included in dev history.
printf '%s\n' 'ARG PHP_V=82' > Dockerfile
git add Dockerfile
git commit --quiet -m 'PHP 8.2 baseline'
old_php_commit="$(git rev-parse HEAD)"

# dev now builds PHP 8.4.
printf '%s\n' 'ARG PHP_V=84' > Dockerfile
git add Dockerfile
git commit --quiet -m 'Move dev to PHP 8.4'
dev_commit="$(git rev-parse HEAD)"

# A PHP 8.4 commit on a separate branch is not part of dev.
git switch --quiet -c php84
printf '%s\n' 'ARG PHP_V=84' '# branch-only change' > Dockerfile
git add Dockerfile
git commit --quiet -m 'PHP 8.4 branch-only commit'
branch_only_commit="$(git rev-parse HEAD)"
git switch --quiet dev

run_case() {
  local name="$1" ref="$2" sha="$3" expected="$4"
  local output="$tmp_dir/output"
  : > "$output"
  GITHUB_REF="$ref" GITHUB_SHA="$sha" GITHUB_OUTPUT="$output" DEV_REF=dev \
    bash "$helper"
  local actual
  actual="$(sed -n 's/^is_dev_tag=//p' "$output")"
  if [[ "$actual" != "$expected" ]]; then
    echo "FAIL: $name: expected $expected, got $actual" >&2
    exit 1
  fi
  echo "PASS: $name -> $actual"
}

run_case 'current PHP release on dev' 'refs/tags/84.27.1' "$dev_commit" true
run_case 'older PHP release in dev history' 'refs/tags/82.27.1' "$old_php_commit" false
run_case 'current PHP tag on older PHP commit' 'refs/tags/84.27.1' "$old_php_commit" false
run_case 'current PHP tag outside dev' 'refs/tags/84.27.2' "$branch_only_commit" false
run_case 'non-version tag on dev' 'refs/tags/v84.27.1' "$dev_commit" false
run_case 'legacy tag on dev' 'refs/tags/1.1.3' "$dev_commit" false
run_case 'ordinary dev branch push' 'refs/heads/dev' "$dev_commit" false
