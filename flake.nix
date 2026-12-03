{
  description = "Home configuration at ~/.dotfiles for two hosts: WSL Ubuntu and Mac.";

  inputs = {
    # Release branches only, never a trunk; flake.lock pins the exact revisions.
    nixpkgs-linux.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    # nix-homebrew pins Homebrew 7.0.15, but container's post-install writes under /opt/homebrew/libexec,
    # which Homebrew's sandbox allows from 7.0.16; drop this and nix-homebrew.package below once
    # nix-homebrew pins 7.0.16. 7.0.18 is the newest whose bin/brew matches nix-homebrew's launcher.
    brew-src = {
      url = "github:Homebrew/brew/7.0.18";
      flake = false;
    };
    # Its own nixpkgs on purpose: it builds with a Go newer than ours carries.
    runner-up.url = "github:kunchenguid/runner-up/v0.1.13";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-linux,
      nix-darwin,
      nix-homebrew,
      brew-src,
      home-manager,
      runner-up,
    }:
    let
      linux = "x86_64-linux";
      # The one place this home names its account; the bootstrap scripts rewrite this line.
      user = "haro";
      pkgsLinux = nixpkgs-linux.legacyPackages.${linux};
      wslUbuntu = self.homeConfigurations."${user}@wsl-ubuntu".activationPackage;
    in
    {
      homeConfigurations."${user}@wsl-ubuntu" = home-manager.lib.homeManagerConfiguration {
        pkgs = pkgsLinux;
        modules = [ ./hosts/wsl-ubuntu.nix ];
        extraSpecialArgs = { inherit user; };
      };

      darwinConfigurations."mac" = nix-darwin.lib.darwinSystem {
        specialArgs = { inherit user; };
        modules = [
          ./hosts/darwin-mac.nix
          nix-homebrew.darwinModules.nix-homebrew
          {
            nix-homebrew.package = brew-src // {
              name = "brew-7.0.18";
              version = "7.0.18";
            };
          }
          home-manager.darwinModules.home-manager
          {
            # Read by `darwin-version --configuration-revision`, which doctor.sh compares with origin/main.
            system.configurationRevision = self.rev or self.dirtyRev or null;
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = {
              inherit user;
              runner-up = runner-up.packages.aarch64-darwin.default;
            };
            home-manager.users.${user} = import ./hosts/mac.nix;
          }
        ];
      };

      formatter.${linux} = pkgsLinux.nixfmt-tree;

      checks.${linux} = {
        wsl-ubuntu-build = wslUbuntu;

        # `nix flake check` does not know `darwinConfigurations`, so this forces the Mac to evaluate
        # on Linux; discarding the string context keeps it an evaluation rather than a Darwin build.
        mac-eval = pkgsLinux.runCommand "dotfiles-mac-eval" { } ''
          echo ${builtins.unsafeDiscardStringContext self.darwinConfigurations.mac.config.system.build.toplevel.drvPath} > "$out"
        '';

        # Built by rebuild.sh and bootstrap.sh before a switch: a green build cannot tell a full profile
        # from one missing the pane shell or the units, and activating that one stops every agent pane.
        wsl-ubuntu-safe = pkgsLinux.runCommand "wsl-ubuntu-safe" { } ''
          for p in home-path/bin/zsh home-path/bin/herdr-pane-shell \
            home-files/.config/systemd/user/herdr.service home-files/.config/systemd/user/herdr-panes.slice; do
            [ -e ${wslUbuntu}/"$p" ] || { echo "wsl-ubuntu-safe: the generation has no $p" >&2; exit 1; }
          done
          touch "$out"
        '';

        transcript-archive = pkgsLinux.runCommand "transcript-archive-test" {
          nativeBuildInputs = [
            (import ./pkgs/transcript-archive/package.nix { pkgs = pkgsLinux; })
            pkgsLinux.zstd
          ];
        } "bash ${./pkgs/transcript-archive/test.sh} && touch $out";
      };
    };
}
