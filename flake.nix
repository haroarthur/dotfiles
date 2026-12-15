{
  description = "Home configuration at ~/.dotfiles for a Mac and Linux, WSL included.";

  inputs = {
    nixpkgs-linux.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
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
      user = "haro";
      pkgsLinux = nixpkgs-linux.legacyPackages.x86_64-linux;
    in
    {
      homeConfigurations.linux = home-manager.lib.homeManagerConfiguration {
        pkgs = pkgsLinux;
        modules = [ ./hosts/linux.nix ];
        extraSpecialArgs = { inherit user; };
      };

      darwinConfigurations.mac = nix-darwin.lib.darwinSystem {
        specialArgs = {
          inherit user brew-src;
          runner-up = runner-up.packages.aarch64-darwin.default;
        };
        modules = [
          nix-homebrew.darwinModules.nix-homebrew
          home-manager.darwinModules.home-manager
          ./hosts/mac.nix
        ];
      };

      formatter.x86_64-linux = pkgsLinux.nixfmt-tree;
      formatter.aarch64-darwin = nixpkgs.legacyPackages.aarch64-darwin.nixfmt-tree;

      checks.x86_64-linux = {
        linux = self.homeConfigurations.linux.activationPackage;

        # `nix flake check` skips darwinConfigurations; this evaluates the Mac on Linux without building it.
        mac-eval = pkgsLinux.runCommand "dotfiles-mac-eval" { } ''
          echo ${builtins.unsafeDiscardStringContext self.darwinConfigurations.mac.config.system.build.toplevel.drvPath} > "$out"
        '';
      };
    };
}
