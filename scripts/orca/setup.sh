#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# setup.sh — prepare a fresh Orca workspace checkout of this repo.
#
# Orca runs this from `scripts.setup` in orca.yaml each time it creates a workspace,
# on whichever machine hosts that workspace. It mirrors the install steps of
# .github/workflows/ci.yml so a workspace and CI start from the same tree:
#
#   1. refuse a Node older than the `engines` field of both packages (>=24)
#   2. `npm ci --ignore-scripts` in product/ and brahma/web/ (each has its own lockfile)
#   3. build the gitignored workbench bundle, without which the Visual Cortex serves
#      a broken page
#
# The Python tooling (forge/, tools/, aether/tools/) uses only the standard library,
# so there is nothing to install for it. SuperCollider, Pure Data and ffmpeg are
# optional system packages: they are reported, never installed, because this script
# must not need root.
#
# Safe to re-run: `npm ci` replaces node_modules and the bundle is rebuilt in place.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

REQUIRED_NODE_MAJOR=24

log() { printf '[setup] %s\n' "$*" >&2; }
die() { printf '[setup] ERROR: %s\n' "$*" >&2; exit 1; }

command -v node >/dev/null 2>&1 || die "node is not installed; Node ${REQUIRED_NODE_MAJOR}+ is required."
command -v npm >/dev/null 2>&1 || die "npm is not installed; it ships with Node ${REQUIRED_NODE_MAJOR}+."

node_major="$(node -p 'process.versions.node.split(".")[0]')"
if [ "$node_major" -lt "$REQUIRED_NODE_MAJOR" ]; then
  die "Node $(node --version) is too old; brahma/web and product require Node ${REQUIRED_NODE_MAJOR}+."
fi
log "node $(node --version), npm $(npm --version)"

for pkg in product brahma/web; do
  [ -f "$pkg/package-lock.json" ] || die "$pkg/package-lock.json is missing; cannot run npm ci."
  log "installing $pkg dependencies"
  npm --prefix "$pkg" ci --ignore-scripts --no-audit --no-fund >&2
done

log "building the workbench bundle"
npm --prefix brahma/web run build:workbench >&2

if command -v python3 >/dev/null 2>&1; then
  log "python3 $(python3 -c 'import platform; print(platform.python_version())')"
else
  log "note: python3 not found; forge/ and tools/ Python tests will not run here."
fi

for tool in ffmpeg sclang pd; do
  command -v "$tool" >/dev/null 2>&1 || log "note: optional tool '$tool' not found (audio render / engine paths are unavailable)."
done

log "workspace ready: 'make smoke' verifies it, 'make serve' starts the Visual Cortex."
