# dotfiles

Home configuration for a Mac (nix-darwin and Home Manager) and Linux (one Home Manager home for WSL and a directly booted distro), cloned to `~/.dotfiles`.
[README.md](README.md) is the reader's entry point; this file is what an agent needs before editing.

- Personal apps never go in the dotfiles, and a rebuild never uninstalls an app the dotfiles do not list.
- Use official installers for tools that ship them and host packages for plain packages; keep custom Nix integration only where there is a concrete blocker, named in the file that keeps it
- Flake inputs track release branches or tags, never a trunk; `flake.lock` pins the exact revisions
- Nothing WSL-only goes in [hosts/linux.nix](hosts/linux.nix). [windows.ps1](windows.ps1) stays one self-contained file that reads no sibling
- Every PR body reports the total Nix+shell line count before and after, computed as `git ls-files '*.nix' '*.sh' | xargs wc -l | tail -1`; never claim "lean" unless that number went down
- Code comments are one line, and only for a reason the code cannot show: a workaround, a constraint, a surprising behaviour. No history (that goes in the commit message), no steps, no restated code, no notes about other repositories
- Drop `pkgs/runner-up-reliability.patch` once upstream caches Linux runner tarballs for Apple container places, mounts shared read-only Git copies for them, bounds runner downloads, holds a sleep assertion while a place runs, pings its broker connection and finds queued jobs no scale-set message told of; check on each `runner-up` bump

Never run `rebuild.sh`, `darwin-rebuild` or `home-manager switch` without being told to.
Prove a change by building, not switching: `nix flake check`, and on the Mac `nix build .#darwinConfigurations.mac.system`.
A change near [pkgs/runner-up.nix](pkgs/runner-up.nix) must leave the built `runner-up` and `container` LaunchAgents plists byte-identical unless it means to change them: a changed one restarts the CI coordinator on the next rebuild.
Run `nix fmt` before committing; new files must be `git add`ed before Nix can see them.

## Maintaining this file

Keep this file for knowledge useful to almost every future agent session in this project.
Do not repeat what the codebase already shows; point to the authoritative file or command instead.
Prefer rewriting or pruning existing entries over appending new ones.
When updating this file, preserve this bar for all agents and keep entries concise.
