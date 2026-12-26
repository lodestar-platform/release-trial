#!/usr/bin/env bash
# set-ref.sh COMMIT [vX.Y.Z]: point every call of the shared CI in .github/workflows at COMMIT, with its version
# comment.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
commit="${1:-}" version="${2:-v0.0.0}"
[[ "${commit}" =~ ^[0-9a-f]{40}$ && "${version}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
  echo "usage: set-ref.sh COMMIT [vX.Y.Z]" >&2
  exit 2
}
sed -i -E "s|(uses: lodestar-platform/pipelines/[^@]+)@.*$|\1@${commit} # ${version}|" .github/workflows/*.yml
grep -h 'uses: lodestar-platform/pipelines/' .github/workflows/*.yml
