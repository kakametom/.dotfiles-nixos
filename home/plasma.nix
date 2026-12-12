{ pkgs, ... }: {
  programs.plasma = {
    enable = true;
    # 設定例（必要に応じて追記していく）
    # workspace = {
    #   lookAndFeel = "org.kde.breezedark.desktop";
    # };
    kwin.virtualDesktops = {
      number = 4;
      rows = 1;
    };

    shortcuts = {
      kwin = {
        "Switch to Desktop 1" = "Ctrl+1";
        "Switch to Desktop 2" = "Ctrl+2";
        "Switch to Desktop 3" = "Ctrl+3";
        "Switch to Desktop 4" = "Ctrl+4";
      };
    };

    # 聞き流し用ブラウザ (Brave) の再生/停止。フォーカスが無くても効く (MPRIS 経由)
    # マウスのボタンからは KDE の「追加のボタン」機能でこのキーを送る
    hotkeys.commands."brave-play-pause" = {
      name = "Brave の再生/停止";
      key = "Meta+Ctrl+Alt+P";
      command = "${pkgs.playerctl}/bin/playerctl --player=brave play-pause";
    };
    # マウスの追加ボタン → 上のショートカット (システム設定 > マウス > 追加のボタン と同じ設定)
    # 全マウス共通。ExtraButton4 は ELECOM IST PRO の空きボタン
    configFile.kcminputrc."ButtonRebinds/Mouse".ExtraButton4 = "Key,Meta+Ctrl+Alt+P";

    # Cinnamonライクなパネルレイアウト
    # 左: アプリランチャー → タスクバー → 右: システムトレイ → 時計
    panels = [
      {
        location = "bottom";
        floating = false;
        hiding = "none";
        widgets = [
          # アプリケーションメニュー（左端）
          { name = "org.kde.plasma.kickoff"; }
          # ウィンドウ一覧（タスクバー）- アイコンのみ、グループ化なし
          {
            iconTasks = {
              iconsOnly = true;
              behavior.grouping.method = "none";
            };
          }
          # 右寄せスペーサー
          { name = "org.kde.plasma.panelspacer"; }
          # 仮想デスクトップ切り替え（Cinnamonライクな番号ボタン）
          { name = "org.kde.plasma.pager"; }
          # キーボードレイアウト切り替え（JP ↔ US）
          { name = "org.kde.plasma.keyboardlayout"; }
          # システムトレイ
          { name = "org.kde.plasma.systemtray"; }
          # デジタル時計
          { name = "org.kde.plasma.digitalclock"; }
        ];
      }
    ];
  };
}
