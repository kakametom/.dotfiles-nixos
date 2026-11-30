{ pkgs, ... }: {
  # Steam（NixOS モジュール経由で 32bit ライブラリやコントローラー用 udev ルールも設定される）
  programs.steam = {
    enable = true;
    # 有志版 Proton。公式 Proton で動かないゲーム用（ゲームのプロパティ → 互換性で選択）
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    # Remote Play / LAN 転送用ポートは開けない（firewall を緩めないため）
    remotePlay.openFirewall = false;
    localNetworkGameTransfers.openFirewall = false;
  };

  # ゲーム起動時に CPU ガバナー等を最適化（起動オプション: gamemoderun %command%）
  programs.gamemode.enable = true;
}
