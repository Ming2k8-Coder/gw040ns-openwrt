#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Package release artifacts, generate NUL-safe SHA256SUMS, verify tag->SHA, and create an atomic draft release.
set -euo pipefail

RELEASE_DIR="${1:?Usage: package-release.sh <release_dir> <tag> <owner/repo> [expected_sha]}"
TAG="${2:?Usage: package-release.sh <release_dir> <tag> <owner/repo> [expected_sha]}"
REPO="${3:?Usage: package-release.sh <release_dir> <tag> <owner/repo> [expected_sha]}"
EXPECTED_SHA="${4:-}"

if [ ! -d "$RELEASE_DIR" ]; then
    echo "Release directory not found: $RELEASE_DIR" >&2
    exit 1
fi

# Verify tag exists on GitHub and resolves to EXPECTED_SHA (fail-closed on missing tag or mismatch)
TAG_OBJ_TYPE="$(gh api "repos/$REPO/git/ref/tags/$TAG" --jq '.object.type')"
TAG_OBJ_SHA="$(gh api "repos/$REPO/git/ref/tags/$TAG" --jq '.object.sha')"
if [ -z "$TAG_OBJ_SHA" ]; then
    echo "Tag $TAG does not exist on $REPO; refusing to create release." >&2
    exit 1
fi
if [ "$TAG_OBJ_TYPE" = "tag" ]; then
    TAG_COMMIT_SHA="$(gh api "repos/$REPO/git/tags/$TAG_OBJ_SHA" --jq '.object.sha')"
else
    TAG_COMMIT_SHA="$TAG_OBJ_SHA"
fi
if [ -n "$EXPECTED_SHA" ] && [ "$TAG_COMMIT_SHA" != "$EXPECTED_SHA" ]; then
    echo "Tag $TAG resolves to $TAG_COMMIT_SHA, expected $EXPECTED_SHA; refusing." >&2
    exit 1
fi

cd "$RELEASE_DIR"
rm -f SHA256SUMS

mapfile -d '' -t FILES < <(find . -maxdepth 1 -type f ! -name 'SHA256SUMS' -printf '%P\0' | LC_ALL=C sort -z)
if [ "${#FILES[@]}" -eq 0 ]; then
    echo "No release artifacts found in $RELEASE_DIR" >&2
    exit 1
fi

for f in "${FILES[@]}"; do
    case "$f" in
        *#* | *$'\n'*)
            echo "Unsupported filename for gh release upload (contains '#' or newline): $f" >&2
            exit 1
            ;;
    esac
done

sha256sum -- "${FILES[@]}" > SHA256SUMS
sha256sum -c SHA256SUMS

IS_PRE=false
if [[ "$TAG" == *-exp* || "$TAG" == *-rc* ]]; then
    IS_PRE=true
fi

# Atomic single POST to create a new draft release (fails with 422 if tag already has a release).
RELEASE_ID="$(gh api -X POST "repos/$REPO/releases" \
    -f tag_name="$TAG" \
    -f target_commitish="${EXPECTED_SHA:-$TAG_COMMIT_SHA}" \
    -f name="$TAG" \
    -F draft=true \
    -F prerelease="$IS_PRE" \
    -F generate_release_notes=true \
    --jq '.id')"

if [ -z "$RELEASE_ID" ]; then
    echo "Failed to obtain created draft release ID" >&2
    exit 1
fi

# Upload assets; on failure, delete ONLY the draft created by this run.
if ! gh release upload "$TAG" --repo "$REPO" -- "${FILES[@]}" SHA256SUMS; then
    echo "Asset upload failed; cleaning up own draft release id=$RELEASE_ID" >&2
    gh api -X DELETE "repos/$REPO/releases/$RELEASE_ID" >/dev/null 2>&1 || true
    exit 1
fi
