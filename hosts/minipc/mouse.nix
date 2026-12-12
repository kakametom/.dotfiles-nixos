{ ... }: {
  # 多ボタンマウスの追加ボタンへの機能割り当て (xremap)
  # 共通の xremap 設定 (hosts/common/xremap.nix) に、minipc 専用のマウス設定を追加する。
  # vbox では VirtualBox のマウス統合を壊さないよう、マウスをつかませない。
  #
  # ボタン名の確認: nix-shell -p evtest --run 'sudo evtest'
  # デバイスは名前ではなく USB ID で指定する (ids:ベンダーID:製品ID)。
  services.xremap = {
    # マウスも xremap の対象にする (--mouse)
    mouse = true;

    config.keymap = [
      {
        name = "ELECOM IST PRO";
        device.only = [ "ids:0x056e:0x018a" ];
        # ボタン名 (libinput debug-events で確認):
        #   BTN_SIDE / BTN_EXTRA = 既定でブラウザの戻る/進む。触らない
        #   BTN_FORWARD / BTN_BACK / BTN_TASK = Linux では既定の機能なし (空き)
        remap = {
          # Brave の再生/停止 (KDE ショートカット、home/plasma.nix)
          BTN_TASK = "Super-Ctrl-Alt-p";
        };
      }
      # Logitech G300s (ids:0x046d:0xc246)
      # G6〜G9 は本体のプロファイルで DPI 切替などに割り当てられていて OS に届かないことがある。
      # その場合は Piper で通常のボタンかキーに書き換えてから、ここで割り当てる。
    ];
  };
}
