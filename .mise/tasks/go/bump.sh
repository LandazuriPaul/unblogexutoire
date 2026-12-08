#!/usr/bin/env bash
#MISE description="Upgrade Go everywhere it's pinned (mise config + lockfile, go.mod), then vet and test"
#USAGE arg "<version>" help="Exact Go version to move to, e.g. 1.27.5"
#
# Examples:
#   mise run go:bump 1.27.5
#
# Go is pinned in two places only: `go` in .mise/config.toml (locked in .mise/mise.lock, which
# CI and the Docker build install from) and the `go` line in go.mod. Commit the three files
# this task changes. Dependabot doesn't read mise configs, so this stays a manual step.
set -euo pipefail

version="${usage_version:?}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Expected an exact Go version such as 1.27.5, got: $version" >&2
  exit 1
fi

root="${MISE_PROJECT_ROOT:-$(git rev-parse --show-toplevel)}"
cd "$root"

# Naming the version keeps the bump on that release (a bare --bump could jump to a new
# minor) and bypasses mise's minimum release age for a release published today.
printf "> Installing Go %s and pinning it in .mise/config.toml...\n" "$version"
mise upgrade --bump "go@$version"

printf "\n> Setting the go line in go.mod...\n"
mise exec -- go mod edit -go="$version" -toolchain=none

# Refresh every platform, not only this machine's: CI and Docker install linux-x64.
printf "\n> Locking for every platform...\n"
mise lock --platform linux-x64,linux-arm64,macos-arm64

actual="$(mise exec -- go env GOVERSION)"
if [[ "$actual" != "go$version" ]]; then
  echo "mise now resolves $actual, expected go$version" >&2
  exit 1
fi

printf "\n> Vetting and testing with %s...\n" "$actual"
mise run vet
mise run test

printf "\n> Done. Review and commit:\n"
git status --short -- .mise/config.toml .mise/mise.lock go.mod
