#!/usr/bin/env bash
set -euo pipefail

is_dev_release=false

if [[ "$GITHUB_REF" == refs/tags/* ]]; then
  tag="${GITHUB_REF#refs/tags/}"
  dev_ref="${DEV_REF:-FETCH_HEAD}"
  dev_php_version="$(git show "$dev_ref:Dockerfile" | sed -nE 's/^ARG PHP_V=([0-9]+)$/\1/p' | head -n 1)"
  tag_php_version="$(git show "$GITHUB_SHA:Dockerfile" | sed -nE 's/^ARG PHP_V=([0-9]+)$/\1/p' | head -n 1)"

  if [[ -z "$dev_php_version" || -z "$tag_php_version" ]]; then
    echo "::error::Could not determine PHP_V from ${dev_ref}:Dockerfile or the tagged commit" >&2
    exit 1
  fi

  if [[ "$tag_php_version" == "$dev_php_version" ]] &&
     [[ "$tag" =~ ^$dev_php_version\.[0-9]+\.[0-9]+$ ]] &&
     git merge-base --is-ancestor "$GITHUB_SHA" "$dev_ref"; then
    is_dev_release=true
  fi
fi

printf 'is_dev_tag=%s\n' "$is_dev_release" >> "$GITHUB_OUTPUT"
