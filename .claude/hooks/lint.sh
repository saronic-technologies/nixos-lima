#!/usr/bin/env bash
# Claude Code PostToolUse hook: runs the repo lint after each file edit and
# hands any failure back to Claude (exit code 2) so it gets fixed straight away.
set -uo pipefail

# The flake only has aarch64-linux outputs, so the lint runs inside the VM.
if [ "$(uname -sm)" != "Linux aarch64" ]; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}" || exit 0

if ! OUTPUT=$(nix run .#lint 2>&1); then
  printf 'nix run .#lint failed:\n%s\n' "${OUTPUT}" >&2
  exit 2
fi
