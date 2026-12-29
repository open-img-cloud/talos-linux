#!/usr/bin/env bash
# Prints the latest stable Talos Linux release on stdout (e.g. 1.14.6): the
# highest vX.Y.Z GitHub release that is neither a draft nor a pre-release
# (patches of older minors are published after newer ones, so /latest is not
# used). Runs in the upstream-watch reusable workflow.
#
# The unauthenticated GitHub API is rate limited per IP and shared runners
# often hit it (HTTP 403). A token is used when one is in the environment
# (GITHUB_TOKEN or GH_TOKEN); if the API still fails, the stable tags are read
# with git ls-remote, which the API limit does not cover.
set -euo pipefail
UA='openimages.cloud-watch'
REPO='siderolabs/talos'
STABLE='^v[0-9]+\.[0-9]+\.[0-9]+$'

auth=()
token=${GITHUB_TOKEN:-${GH_TOKEN:-}}
[[ -n "$token" ]] && auth=(-H "Authorization: Bearer $token")

if json=$(curl -fsSL --retry 3 --retry-delay 5 -A "$UA" "${auth[@]}" \
      "https://api.github.com/repos/$REPO/releases?per_page=50"); then
  v=$(printf '%s' "$json" \
    | jq -r '.[] | select(.draft == false and .prerelease == false) | .tag_name' \
    | grep -E "$STABLE" | sort -V | tail -1 || true)
else
  echo "::warning::GitHub API unreachable for $REPO, falling back to git tags" >&2
  v=$(git ls-remote --tags --refs "https://github.com/$REPO.git" \
    | awk '{sub("refs/tags/","",$2); print $2}' \
    | grep -E "$STABLE" | sort -V | tail -1 || true)
fi

[[ -n "${v:-}" ]] || { echo "::error::no stable Talos release found" >&2; exit 1; }
printf '%s\n' "${v#v}"
