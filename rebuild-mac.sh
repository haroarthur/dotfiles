#!/usr/bin/env bash
# Owns every later change to the Mac, from the registered clone at ~/.dotfiles: bring it to origin/main,
# run nix-darwin's checks, then switch.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
[ "$(uname -s)" = Darwin ] || { echo "rebuild-mac.sh is for macOS only" >&2; exit 1; }
[ "$DIR" = "$HOME/.dotfiles" ] || { echo "rebuild-mac.sh expects the registered clone at ~/.dotfiles (got $DIR)" >&2; exit 1; }

# A merge never reaches the clone on its own. The pull may rewrite this script, so the new one reruns.
[ "$(git -C "$DIR" branch --show-current)" = main ] || { echo "refusing: ~/.dotfiles is not on main" >&2; exit 1; }
[ -z "$(git -C "$DIR" status --porcelain --untracked-files=no)" ] || { echo "refusing: ~/.dotfiles has uncommitted changes" >&2; exit 1; }
git -C "$DIR" fetch --quiet origin main
if [ "$(git -C "$DIR" rev-parse HEAD)" != "$(git -C "$DIR" rev-parse FETCH_HEAD)" ]; then
  git -C "$DIR" merge-base --is-ancestor HEAD FETCH_HEAD || { echo "refusing: ~/.dotfiles has commits origin/main lacks" >&2; exit 1; }
  git -C "$DIR" merge --ff-only --quiet FETCH_HEAD
  exec "$DIR/rebuild-mac.sh" "$@"
fi

# switch points the system profile at the new generation before its checks run, so a failed check
# (an undeclared Homebrew install, say) would leave a half-applied system; check first changes nothing.
# --inputs-from: the nix-darwin this flake locks, the same way bootstrap-mac.sh resolves it.
# nix by path: a Terminal opened from another shell keeps nix-darwin's set-environment guard, not its PATH.
darwin_rebuild() {
  sudo /nix/var/nix/profiles/default/bin/nix run --no-update-lock-file --inputs-from "$DIR" nix-darwin#darwin-rebuild -- "$1" --flake "$DIR#mac"
}
darwin_rebuild check
darwin_rebuild switch
