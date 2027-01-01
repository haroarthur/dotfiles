# dotfiles

Home configuration for a Mac and for Linux, WSL included, cloned to `~/.dotfiles`. It sets up what
coding agents need: git and gh, Node.js, ripgrep, jq, shellcheck, Claude Code, Codex and the Google
Cloud SDK, plus the agent rulebook and Claude's settings. Your own apps stay outside it.

| Path | What it holds |
| --- | --- |
| `flake.nix` | The two configurations, `mac` and `linux`, and the checks CI runs |
| `hosts/home.nix` | The home both share: packages, session variables, the rulebook link, Claude's settings |
| `hosts/mac.nix` | macOS settings, the Homebrew list and the Mac's Home Manager user |
| `hosts/linux.nix` | The Linux home, the same under WSL and on a directly booted distro |
| `pkgs/runner-up.nix` | The Mac's [runner-up](https://github.com/kunchenguid/runner-up) coordinator, patched until a release carries the fix, and the agent that rebuilds its images |
| `home/` | The rulebook every agent reads, Claude's tracked settings and Herdr's config seed |
| `rebuild.sh` | Brings a machine to `origin/main` |
| `windows.ps1` | Installs WSL Ubuntu 26.04 and writes `.wslconfig` |

## A new machine

On Windows, first run `windows.ps1` from an administrator PowerShell, then reboot, open Ubuntu and
create the account:

```powershell
irm https://raw.githubusercontent.com/haroarthur/dotfiles/main/windows.ps1 | iex
```

Then, on the Mac or in Linux:

```sh
curl -fsSL https://install.determinate.systems/nix | sh -s -- install --no-confirm
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
nix shell nixpkgs#gh nixpkgs#git -c sh -c 'gh auth login && GH_PATH=gh gh auth setup-git && gh repo clone haroarthur/dotfiles ~/.dotfiles'
~/.dotfiles/rebuild.sh
```

The account is named in `flake.nix` (`user = "haro"`); change it there for another name.

## Changing a machine

`./rebuild.sh` fetches `origin/main`, fast-forwards the clone and switches the host: `darwin-rebuild`
on a Mac, which asks for your password, and `home-manager` on Linux. It refuses a clone that is off
`main`, has uncommitted changes or has commits `main` lacks. It then installs Claude Code, Codex and
the Google Cloud SDK where they are missing, and never updates one that is there.

`nix flake check` proves a change without switching: CI runs it on every pull request, building the
Linux home and evaluating the Mac.

On the Mac, Homebrew installs what `hosts/mac.nix` lists and leaves everything else alone: a rebuild
never upgrades, stops on or removes an app the list does not name.

## Mac apps that need a hand step

- Tailscale: sign in, and approve its network extension when macOS asks.
- OneDrive: sign in.

## GitHub Actions jobs on the Mac

runner-up runs GitHub Actions jobs in fresh Linux guests from Apple's
[container](https://github.com/apple/container), each deleted when its job ends.

- The setup file names the repositories it serves, so it is not here. Make
  `~/Library/Application Support/runner-up/config.json` with
  `runner-up init --repo OWNER/REPO --pool LABEL` and
  `runner-up machine add mac --provider container --image IMAGE --place-cores 2 --place-memory 6144`,
  then check it with `runner-up check-config`. The coordinator stays idle until the file exists.
- Jobs ask for the pool with `runs-on: LABEL`; jobs from forks' pull requests are refused.
- The coordinator reads `gh auth token` and stores no token; the account needs admin rights on each
  repository.
- `runner-up status` lists places and waiting jobs; the log is `~/Library/Logs/runner-up.log`.
- To rebuild IMAGE when its repository changes, clone that repository into
  `~/Library/Application Support/runner-images/`. The clone is the agent's: it overwrites the files.
  Every 10 minutes the agent fetches each clone's default branch. For a commit it has not tried, it
  runs the clone's `.github/runner/build.sh` with the Mac kept awake, then stops the image builder
  if that build started it. An unchanged branch runs nothing, and a failed build waits for the next
  commit. Container places also mount each clone's `.git` read-only so checkouts reuse its objects
  instead of downloading full history. The log is `~/Library/Logs/runner-images.log`.

Once, after the first rebuild: `container system kernel set --recommended`.
