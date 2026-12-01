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

  # Valve 製のマイクロコンポジタ。ゲームを固定解像度で描かせ、ウィンドウへは拡大して表示する
  # ウィンドウサイズを変えると入力判定がずれるゲーム用
  # （起動オプション例: gamescope -w 1920 -h 1080 -W 2560 -H 1440 -- %command%）
  programs.gamescope.enable = true;
}
