{
  config,
  lib,
  pkgs,
  ...
}:

# The home both hosts share: tools, session variables, the agent rulebook and Claude's settings.

let
  rulebook = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home/AGENTS.md";
in
{
  home.stateVersion = "26.05";

  home.packages = with pkgs; [
    gh
    git
    jq
    nodejs
    ripgrep
    shellcheck
  ];

  # rebuild.sh installs Claude Code, Codex and gcloud there, and Home Manager adds it to no PATH by itself.
  home.sessionPath = [ "$HOME/.local/bin" ];

  home.sessionVariables = {
    EDITOR = "vim";
    # nixpkgs wraps gh, so `gh auth setup-git` would record the wrapper's store path, which garbage collection deletes.
    GH_PATH = "gh";
    # In the environment, not settings.json, so Claude cannot drop them when it rewrites that file.
    CLAUDE_CODE_AUTO_COMPACT_WINDOW = "500000";
    CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING = "1";
    CLAUDE_CODE_DISABLE_AUTO_MEMORY = "1";
    CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY = "1";
  };

  home.file.".claude/CLAUDE.md".source = rulebook;
  home.file.".codex/AGENTS.md".source = rulebook;

  # Merged, never linked: Claude rewrites its own settings file.
  home.activation.claudeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    settings="$HOME/.claude/settings.json"
    live="$settings"
    [ -e "$live" ] || live=/dev/null
    merged="$(${pkgs.jq}/bin/jq -s 'reduce .[] as $x ({}; . * $x)' "$live" ${../home/.claude/settings.json})"
    run mkdir -p "$HOME/.claude"
    run ${pkgs.coreutils}/bin/tee "$settings" <<<"$merged" >/dev/null
  '';
}
