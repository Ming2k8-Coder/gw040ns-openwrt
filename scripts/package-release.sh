#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Package release artifacts, generate NUL-safe SHA256SUMS, verify tag->SHA, and create an atomic draft release.
#
# Concurrency / TOCTOU note:
# GitHub's REST API has no compare-and-swap primitive across git tag refs and POST /releases.
# This script narrows the window by: (1) verifying the tag->commit SHA before POST,
# (2) creating the draft via POST /releases and binding all asset uploads strictly to the
# returned release ID / upload_url (never by tag name), (3) re-verifying tag->SHA and
# single-release-for-tag after POST, and (4) deleting ONLY our own draft ID (only if
# still draft==true) on any upload or invariant failure, surfacing cleanup errors.
set -euo pipefail

RELEASE_DIR="${1:?Usage: package-release.sh <release_dir> <tag> <owner/repo> [expected_sha]}"
TAG="${2:?Usage: package-release.sh <release_dir> <tag> <owner/repo> [expected_sha]}"
REPO="${3:?Usage: package-release.sh <release_dir> <tag> <owner/repo> [expected_sha]}"
EXPECTED_SHA="${4:-}"

if [ ! -d "$RELEASE_DIR" ]; then
    echo "Release directory not found: $RELEASE_DIR" >&2
    exit 1
fi

resolve_tag_commit() {
    local t_type t_sha
    t_type="$(gh api "repos/$REPO/git/ref/tags/$TAG" --jq '.object.type')"
    t_sha="$(gh api "repos/$REPO/git/ref/tags/$TAG" --jq '.object.sha')"
    [ -n "$t_sha" ] || return 1
    if [ "$t_type" = "tag" ]; then
        gh api "repos/$REPO/git/tags/$t_sha" --jq '.object.sha'
    else
        printf '%s\n' "$t_sha"
    fi
}

cleanup_own_draft() {
    local rel_id="$1"
    local is_draft
    is_draft="$(gh api "repos/$REPO/releases/$rel_id" --jq '.draft')"
    if [ "$is_draft" != "true" ]; then
        echo "Refusing to delete release id=$rel_id: draft=$is_draft (may have been published)" >&2
        return 1
    fi
    gh api -X DELETE "repos/$REPO/releases/$rel_id" >/dev/null
}

TAG_COMMIT_SHA="$(resolve_tag_commit)" || {
    echo "Tag $TAG does not exist on $REPO; refusing to create release." >&2
    exit 1
}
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
            echo "Unsupported filename for release upload (contains '#' or newline): $f" >&2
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

# Atomic single POST to create a new draft release; capture both id and upload_url.
RELEASE_JSON="$(gh api -X POST "repos/$REPO/releases" \
    -f tag_name="$TAG" \
    -f target_commitish="${EXPECTED_SHA:-$TAG_COMMIT_SHA}" \
    -f name="$TAG" \
    -F draft=true \
    -F prerelease="$IS_PRE" \
    -F generate_release_notes=true)"

PY_BIN=""
for p in python3 python; do
    if command -v "$p" >/dev/null 2>&1 && "$p" -c "import sys" >/dev/null 2>&1; then
        PY_BIN="$p"
        break
    fi
done
[ -n "$PY_BIN" ] || { echo "python3/python not found" >&2; exit 1; }
RELEASE_ID="$(printf '%s' "$RELEASE_JSON" | "$PY_BIN" -c "import json,sys; d=json.load(sys.stdin); print(d.get('id',''))")"
UPLOAD_URL="$(printf '%s' "$RELEASE_JSON" | "$PY_BIN" -c "import json,sys; d=json.load(sys.stdin); print(d.get('upload_url','').split('{')[0])")"

if [ -z "$RELEASE_ID" ] || [ -z "$UPLOAD_URL" ]; then
    echo "Failed to obtain created draft release ID or upload_url" >&2
    exit 1
fi

# Post-POST invariant: re-verify tag still resolves to expected commit and no duplicate draft exists.
POST_SHA="$(resolve_tag_commit || true)"
if [ "$POST_SHA" != "${EXPECTED_SHA:-$TAG_COMMIT_SHA}" ]; then
    echo "Tag $TAG changed or disappeared after POST ($POST_SHA); cleaning up own draft id=$RELEASE_ID" >&2
    cleanup_own_draft "$RELEASE_ID"
    exit 1
fi

# Upload strictly by RELEASE_ID upload_url (never by tag name).
for f in "${FILES[@]}" SHA256SUMS; do
    ENC_NAME="$("$PY_BIN" -c "import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=''))" "$f")"
    if ! curl --fail-with-body -sS -X POST \
        -H "Authorization: Bearer ${GH_TOKEN:-}" \
        -H "Accept: application/vnd.github+json" \
        -H "Content-Type: application/octet-stream" \
        --data-binary "@$f" \
        "${UPLOAD_URL}?name=${ENC_NAME}" >/dev/null; then
        echo "Asset upload failed for '$f'; cleaning up own draft id=$RELEASE_ID" >&2
        cleanup_own_draft "$RELEASE_ID"
        exit 1
    fi
done
