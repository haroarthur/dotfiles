{
  config,
  user,
  runner-up,
  ...
}:

# From its flake, not install.sh: the switch that loads this agent must also bring the binary it runs.

let
  home = config.home.homeDirectory;
  setup = "${home}/Library/Application Support/runner-up/config.json";
  patchedRunnerUp = runner-up.overrideAttrs (prev: {
    patches = (prev.patches or [ ]) ++ [ ./runner-up-reliability.patch ];
  });
in
{
  home.packages = [ patchedRunnerUp ];

  launchd.agents.runner-up = {
    enable = true;
    config = {
      ProgramArguments = [
        "${patchedRunnerUp}/bin/runner-up"
        "serve"
        "--config"
        setup
      ];
      # gh reads its sign-in from the login keychain, so this is an agent, not a daemon.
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

  # An agent in the login domain, where `container system status` looks; no KeepAlive, as `system start` exits.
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
