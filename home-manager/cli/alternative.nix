{ lib, pkgs, ... }:

let
  # Pi liveness checks in the e2e tests can match unrelated host processes on unsandboxed darwin builds. / サンドボックス外の darwin ビルドでは e2e テストの Pi 稼働判定が無関係なホストプロセスに反応するため skip する。
  atuinPackage = pkgs.atuin.overrideAttrs (old: {
    checkFlags = (old.checkFlags or [ ]) ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      "--skip=a_diverged_copy_resumes_only_as_chosen::agent_4_Agent__Pi"
      "--skip=a_session_gone_on_with_elsewhere_catches_up_where_it_came_from::agent_3_Agent__Pi"
    ];
  });
in
{
  # Add alternative CLI tools like zoxide and atuin

  # Fast directory navigation
  programs.zoxide = {
    enable = true;
    # Optional: Add aliases or other zoxide settings if needed
    # enableZshIntegration = true; # Assuming zsh is used, adjust if needed
  };

  # Enhanced shell history search
  programs.atuin = {
    enable = true;
    package = atuinPackage;
    enableFishIntegration = false; # Explicitly disable fish integration handled by the module
    # Pass flags to `atuin init fish` command
    flags = [ "--disable-ctrl-r" "--disable-up-arrow" ];
    # Configure atuin settings
    settings = {
      # auto_sync = true;
      # Use attribute set for keybindings instead of configText
      keymap_mode = "emacs"; # Explicitly set keymap mode
      keymap = {
        emacs = {
          # Assuming default Emacs keymap mode. Change to 'vim' if needed.
          # Assign Ctrl+R to "no-op" (no operation) to free it up.
          ctrl_r = "no-op";
          # You can add other keybindings here if needed, for example:
          # page_up = "page_up";
          # page_down = "page_down";
        };
      };
    };
  };
}
