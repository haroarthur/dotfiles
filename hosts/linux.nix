{ user, ... }:

# The Linux home, the same under WSL and on a directly booted distro.

{
  imports = [ ./home.nix ];

  home.username = user;
  home.homeDirectory = "/home/${user}";

  programs.bash.enable = true;

  # Home Manager's own systemctl can be newer than the distro's user manager, which then refuses it.
  systemd.user.systemctlPath = "/usr/bin/systemctl";
}
