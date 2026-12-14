#!/usr/bin/env bash
# Brings this machine to origin/main of ~/.dotfiles: Nix if missing, the host switch, then the tools that
# ship their own installers.
set -euo pipefail
dir="$HOME/.dotfiles"
die() {
  echo "refusing: $*" >&2
  exit 1
}
[ "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)" = "$dir" ] || die "this is not the clone at $dir"

# By path: a Terminal opened from another shell can lack Nix on PATH.
nix=/nix/var/nix/profiles/default/bin/nix
[ -x "$nix" ] || curl -fsSL https://install.determinate.systems/nix | sh -s -- install --no-confirm
export PATH="$HOME/.local/bin:/etc/profiles/per-user/$USER/bin:$HOME/.nix-profile/bin:/opt/homebrew/bin:$PATH"

if [ "$(uname -s)" = Darwin ]; then nixpkgs=nixpkgs; else nixpkgs="nixpkgs-linux"; fi
# Until the Xcode tools are installed, the Mac's /usr/bin/git is a stub.
gitbin="$("$nix" build --no-link --print-out-paths --inputs-from "$dir" "$nixpkgs#git")/bin/git"
git() { "$gitbin" -C "$dir" "$@"; }

[ "$(git branch --show-current)" = main ] || die "$dir is not on main"
[ -z "$(git status --porcelain --untracked-files=no)" ] || die "$dir has uncommitted changes"
git fetch --quiet origin main
if [ "$(git rev-parse HEAD)" != "$(git rev-parse FETCH_HEAD)" ]; then
  git merge-base --is-ancestor HEAD FETCH_HEAD || die "$dir has commits origin/main lacks"
  git merge --ff-only --quiet FETCH_HEAD
  exec "$dir/rebuild.sh" "$@"
fi

if [ "$(uname -s)" = Darwin ]; then
  sudo "$nix" run --no-update-lock-file --inputs-from "$dir" nix-darwin#darwin-rebuild -- switch --flake "$dir#mac"
else
  "$nix" run --no-update-lock-file --inputs-from "$dir" home-manager -- switch --flake "$dir#linux" -b backup
fi

command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash
command -v codex >/dev/null || npm install --global --prefix "$HOME/.local" @openai/codex
sdk="$HOME/google-cloud-sdk"
if [ ! -x "$sdk/bin/bq" ]; then
  # The installer refuses an existing folder, and one that died halfway has gcloud but no bq.
  rm -rf "$sdk"
  curl -fsSL https://sdk.cloud.google.com | CLOUDSDK_CORE_DISABLE_PROMPTS=1 CLOUDSDK_INSTALL_DIR="$HOME" bash
fi
mkdir -p "$HOME/.local/bin"
for tool in gcloud bq gsutil; do ln -sfn "$sdk/bin/$tool" "$HOME/.local/bin/$tool"; done
