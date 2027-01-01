{
  config,
  pkgs,
  user,
  runner-up,
  ...
}:

# From its flake, not install.sh: the switch that loads this agent must also bring the binary it runs.

let
  home = config.home.homeDirectory;
  setup = "${home}/Library/Application Support/runner-up/config.json";
  runnerImages = "${home}/Library/Application Support/runner-images";
  patchedRunnerUp = runner-up.overrideAttrs (prev: {
    patches = (prev.patches or [ ]) ++ [ ./runner-up-reliability.patch ];
  });
  # gh and ssh read their sign-ins from the login keychain, so these are agents, not daemons.
  environment = {
    HOME = home;
    PATH = "/etc/profiles/per-user/${user}/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin";
  };
  buildImages = pkgs.writeShellApplication {
    name = "runner-images";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      shopt -s nullglob
      for clone in "$1"/*/; do
        GIT_SSH_COMMAND="ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o BatchMode=yes" timeout 120s git -C "$clone" fetch --quiet origin HEAD || continue
        commit=$(git -C "$clone" rev-parse FETCH_HEAD)
        # One try per commit, so a build that always fails does not download again every ten minutes.
        [ "$commit" != "$(git -C "$clone" rev-parse --quiet --verify refs/last-build || true)" ] || continue
        git -C "$clone" checkout --quiet --force --detach "$commit"
        # Empty while the builder is stopped; fails while the container system is down, so the commit is tried again.
        builder=$(container builder status --quiet)
        echo "$(date '+%F %T') running $clone.github/runner/build.sh at $commit"
        # Holds off idle sleep, which would cut the build's downloads.
        caffeinate -i "$clone.github/runner/build.sh" || echo "$(date '+%F %T') build.sh failed"
        [ -n "$builder" ] || container builder stop
        git -C "$clone" update-ref refs/last-build "$commit"
      done
    '';
  };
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
      EnvironmentVariables = environment // {
        RUNNER_UP_GIT_CACHE = runnerImages;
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
      # `system start` derives CONTAINER_INSTALL_ROOT from this path, and plugins live under opt/container/libexec.
      ProgramArguments = [
        "/opt/homebrew/opt/container/bin/container"
        "system"
        "start"
        "--disable-kernel-install"
      ];
      RunAtLoad = true;
      StandardOutPath = "${home}/Library/Logs/container.log";
      StandardErrorPath = "${home}/Library/Logs/container.log";
    };
  };

  launchd.agents.runner-images = {
    enable = true;
    config = {
      ProgramArguments = [
        "${buildImages}/bin/runner-images"
        runnerImages
      ];
      EnvironmentVariables = environment;
      RunAtLoad = true;
      StartInterval = 600;
      StandardOutPath = "${home}/Library/Logs/runner-images.log";
      StandardErrorPath = "${home}/Library/Logs/runner-images.log";
    };
  };
}
