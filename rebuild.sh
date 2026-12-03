#!/usr/bin/env bash
# Owns every later change to the WSL host: the wsl-ubuntu-safe guard, then the switch - no flag and
# no environment variable overrides it.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
[ "$DIR" = "$HOME/.dotfiles" ] || { echo "rebuild.sh expects the registered clone at ~/.dotfiles (got $DIR)" >&2; exit 1; }

# A merge never reaches the clone on its own. The pull may rewrite this script, so the new one reruns.
[ "$(git -C "$DIR" branch --show-current)" = main ] || { echo "refusing: ~/.dotfiles is not on main" >&2; exit 1; }
[ -z "$(git -C "$DIR" status --porcelain --untracked-files=no)" ] || { echo "refusing: ~/.dotfiles has uncommitted changes" >&2; exit 1; }
git -C "$DIR" fetch --quiet origin main
if [ "$(git -C "$DIR" rev-parse HEAD)" != "$(git -C "$DIR" rev-parse FETCH_HEAD)" ]; then
  git -C "$DIR" merge-base --is-ancestor HEAD FETCH_HEAD || { echo "refusing: ~/.dotfiles has commits origin/main lacks" >&2; exit 1; }
  git -C "$DIR" merge --ff-only --quiet FETCH_HEAD
  exec "$DIR/rebuild.sh" "$@"
fi

# The guard is flake.nix's; a hand-run `home-manager switch` skips it.
echo "==> Building the wsl-ubuntu-safe guard"
nix build --no-update-lock-file --no-link "$HOME/.dotfiles#checks.x86_64-linux.wsl-ubuntu-safe" \
  || { echo "refusing the live switch: the built profile failed flake.nix's wsl-ubuntu-safe guard." >&2; exit 1; }

exec home-manager switch --flake "$HOME/.dotfiles#$(whoami)@wsl-ubuntu" -b backup
