#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Package release artifacts, generate NUL-safe SHA256SUMS, and create an atomic draft release.
set -euo pipefail

RELEASE_DIR="${1:?Usage: package-release.sh <release_dir> <tag> <owner/repo>}"
TAG="${2:?Usage: package-release.sh <release_dir> <tag> <owner/repo>}"
REPO="${3:?Usage: package-release.sh <release_dir> <tag> <owner/repo>}"

if [ ! -d "$RELEASE_DIR" ]; then
    echo "Release directory not found: $RELEASE_DIR" >&2
    exit 1
fi

cd "$RELEASE_DIR"
rm -f SHA256SUMS

mapfile -d '' -t FILES < <(find . -maxdepth 1 -type f ! -name 'SHA256SUMS' -printf '%P\0' | LC_ALL=C sort -z)
if [ "${#FILES[@]}" -eq 0 ]; then
    echo "No release artifacts found in $RELEASE_DIR" >&2
    exit 1
fi

sha256sum -- "${FILES[@]}" > SHA256SUMS
sha256sum -c SHA256SUMS

ARGS=(
    "$TAG"
    --repo "$REPO"
    --draft
    --generate-notes
)
if [[ "$TAG" == *-exp* || "$TAG" == *-rc* ]]; then
    ARGS+=(--prerelease)
fi

# gh release create issues an atomic POST /releases and fails closed if the tag/release already exists.
gh release create "${ARGS[@]}" -- "${FILES[@]}" SHA256SUMS
