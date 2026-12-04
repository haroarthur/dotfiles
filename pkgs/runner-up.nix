{
  config,
  user,
  runner-up,
  ...
}:

# Owns the Mac's runner-up coordinator, which runs GitHub Actions jobs in Apple container guests here,
# and the login agent that starts container's services for it.
# runner-up comes from its flake, not its install.sh, because the switch that loads this agent must
# also bring the binary it runs; the setup file is not here because it names private repositories.

let
  home = config.home.homeDirectory;
  setup = "${home}/Library/Application Support/runner-up/config.json";
in
{
  home.packages = [ runner-up ];

  launchd.agents.runner-up = {
    enable = true;
    config = {
      ProgramArguments = [
        "${runner-up}/bin/runner-up"
        "serve"
        "--config"
        setup
      ];
      # gh for the sign-in, read from the login keychain, which is why this is an agent and not a daemon;
      # container for the guests.
      EnvironmentVariables = {
        HOME = home;
        PATH = "/etc/profiles/per-user/${user}/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin";
      };
      # Idle until the setup file exists, so a machine without one never respawns a failing coordinator.
      KeepAlive.PathState.${setup} = true;
      # A coordinator restart must leave running jobs' place runners alone.
      AbandonProcessGroup = true;
      StandardOutPath = "${home}/Library/Logs/runner-up.log";
      StandardErrorPath = "${home}/Library/Logs/runner-up.log";
    };
  };

  # container registers its services in the launchd domain that starts it, and `container system status`
  # looks in the login one (gui/), so an agent; `system start` exits once they answer, so no KeepAlive.
  launchd.agents.container = {
    enable = true;
    config = {
      ProgramArguments = [
        "/opt/homebrew/bin/container"
        "system"
        "start"
        "--disable-kernel-install"
      ];
      RunAtLoad = true;
      StandardOutPath = "${home}/Library/Logs/container.log";
      StandardErrorPath = "${home}/Library/Logs/container.log";
    };
  };
}
