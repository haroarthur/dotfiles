{
  lib,
  user,
  brew-src,
  runner-up,
  ...
}:

{
  nix.enable = false; # Determinate Nix manages the daemon
  nixpkgs.hostPlatform = "aarch64-darwin";
  networking.hostName = "Arthurs-MacBook-Pro";
  system.primaryUser = user;
  system.stateVersion = 6;
  users.users.${user}.home = "/Users/${user}";

  # nix-darwin's /etc/zshenv replaces PATH, so without this no shell reaches the brews.
  environment.systemPath = lib.mkOrder 1100 [ "/opt/homebrew/bin" ];
  environment.variables.HOMEBREW_NO_ANALYTICS = "1";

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
    # Takes over a Homebrew already at /opt/homebrew instead of refusing it.
    autoMigrate = true;
    # container's post-install writes under /opt/homebrew/libexec, which Homebrew's sandbox allows only
    # from 7.0.16, newer than nix-homebrew's pin; 7.0.18 is the newest that fits nix-homebrew's launcher.
    package = brew-src // {
      name = "brew-7.0.18";
      version = "7.0.18";
    };
  };

  homebrew = {
    enable = true;
    # "none" leaves every app this list does not name alone: a rebuild neither stops on it nor removes it.
    onActivation.cleanup = "none";
    # Takes over an app that was installed outside Homebrew instead of failing on it.
    onActivation.extraFlags = [ "--force" ];
    brews = [
      "container"
      "ffmpeg"
    ];
    casks = [
      "antigravity"
      "antigravity-cli"
      "claude-code"
      "google-chrome"
      # Bundle installs plain casks in one batch without --cask, where onedrive resolves to a Linux-only
      # formula; a cask with args installs alone with --cask.
      {
        name = "onedrive";
        args.require_sha = true;
      }
      "tailscale-app"
    ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit user runner-up; };
    users.${user} =
      { pkgs, ... }:
      {
        imports = [
          ./home.nix
          ../pkgs/runner-up.nix
        ];
        # gcloud needs python3 3.10 or newer, and /usr/bin/python3 is a stub until the Xcode tools are
        # installed. mcf-lake's dashboard venv also runs on this one.
        home.packages = [
          pkgs.nerd-fonts.hack
          pkgs.python3
        ];
        programs.zsh = {
          enable = true;
          shellAliases.".." = "cd ..";
        };
      };
  };
}
