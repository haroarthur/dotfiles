{ lib, user, ... }:

# Owns the Mac's system layer: nix-darwin defaults and the Homebrew casks Nix does not carry.

{
  nix.enable = false; # Determinate already manages the daemon

  # nix-darwin's /etc/zshenv REPLACES PATH with environment.systemPath, so without this the brews are
  # unreachable from every shell, Herdr panes included. 1100 sits between the Nix profiles and /usr/bin;
  # enableZshIntegration only reaches /etc/zshrc, which a non-interactive login shell skips.
  environment.systemPath = lib.mkOrder 1100 [ "/opt/homebrew/bin" ];

  # Homebrew reads this on every run; declared here so analytics stay off without a one-time `brew analytics off`.
  environment.variables.HOMEBREW_NO_ANALYTICS = "1";

  nixpkgs.config.allowUnfree = true;
  nixpkgs.hostPlatform = "aarch64-darwin";

  system.primaryUser = user;
  users.users.${user}.home = "/Users/${user}";
  system.stateVersion = 6;
  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      KeyRepeat = 2;
      InitialKeyRepeat = 15;
      _HIHideMenuBar = true;
      AppleShowAllExtensions = true;
    };
    dock.autohide = true;
    finder.FXPreferredViewStyle = "Nlsv";
    finder.CreateDesktop = false;
    trackpad.Clicking = true;
  };

  nix-homebrew = {
    enable = true;
    inherit user;

    # A day-one Mac, and every hosted macOS runner, usually has Homebrew at /opt/homebrew already;
    # without this nix-homebrew refuses that prefix and aborts the switch instead of taking it over.
    autoMigrate = true;
  };

  homebrew = {
    enable = true;
    # Leave onActivation.upgrade at its false default: rebuilds must not upgrade installed brews.
    # check, not uninstall: an undeclared install aborts the switch before it changes anything, and
    # names itself, instead of being uninstalled. Anything kept by hand must be listed below.
    onActivation.cleanup = "check";
    onActivation.autoUpdate = false; # bumps are attended
    onActivation.extraFlags = [ "--force" ];
    # nix-homebrew leaves taps mutable, so these need no flake input.
    taps = [
      "automic-vault/isotopes"
      "infinitary-labs/tap"
    ];
    brews = [
      "herdr"
      "blueutil"
      # Keg-only: its ffmpeg reaches PATH only through a hand `brew link --force`.
      "ffmpeg-full"
      "whisper.cpp"
      # Apple's Linux guests for runner-up's places, started by pkgs/runner-up.nix's agent: `brew services`
      # under the activation's sudo starts it in user/501 and fails on every later rebuild.
      "container"
    ];
    casks = [
      "wezterm"
      "antigravity"
      "antigravity-cli"
      "claude"
      "claude-code"
      # Driven by chrome-devtools-axi.
      "google-chrome"
      "maccy"
      # brew bundle batch-installs plain casks without --cask, where onedrive resolves to the Linux-only
      # onedrive-cli formula. A cask with args installs alone with --cask; it ships a checksum, so
      # require_sha changes nothing else. The full token does not help: bundle strips homebrew/cask/.
      {
        name = "onedrive";
        args.require_sha = true;
      }
      "opensuperwhisper"
      "paper-design"
      "rectangle"
      "spotify"
      "steam"
      "tailscale-app"
      "automic-vault/isotopes/automic-vault"
    ];
  };
}
