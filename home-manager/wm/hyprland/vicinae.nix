{ pkgs, ... }:
{
  # Vicinae launcher daemon with GUI-editable settings. / Vicinae ランチャー常駐サービスと GUI 編集可能な設定。
  programs.vicinae = {
    enable = true;
    package = pkgs.vicinae;
    mutableSettings = true;
    enableFirefoxIntegration = false;
    systemd = {
      enable = true;
      autoStart = true;
      target = "graphical-session.target";
    };
  };
}
