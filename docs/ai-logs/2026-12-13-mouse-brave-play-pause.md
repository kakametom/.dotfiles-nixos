# マウスの空きボタンで聞き流し用 Brave の再生/停止を操作

作業用とは別に、YouTube を聞き流すためのブラウザ (Brave) を起動している。
フォーカスが無くても、マウスの空きボタンで Brave の再生と停止を切り替えられるようにした (PR #14)。

## 背景

- minipc (KDE Plasma 6 / Wayland) には多ボタンマウスが 2 台つながっている。
- 最初の依頼は「多ボタンマウスに機能を割り振る方法の調査」。割り当てる機能は未定だった。
- 途中で「フォーカスの無い聞き流し用ブラウザで再生/停止したい」という具体的な用途が決まった。

## 調査結果

### マウス

| マウス | USB ID | 追加ボタン (evdev) | 備考 |
|---|---|---|---|
| Logitech G300s | 046d:c246 | G6〜G9 は本体のプロファイル次第 | libratbag (Piper) が対応 (`logitech-g300.device`) |
| ELECOM IST PRO | 056e:018a | `BTN_SIDE` / `BTN_EXTRA` / `BTN_FORWARD` / `BTN_BACK` / `BTN_TASK` | hid-generic で全ボタンを認識。同名のデバイスが 4 つある |

- `BTN_SIDE` / `BTN_EXTRA` は既定でブラウザの戻る/進む。`BTN_FORWARD` / `BTN_BACK` / `BTN_TASK` は Linux では既定の機能が無い。
- ボタン名の確認には `libinput debug-events` を使った。

### 割り当て方式の比較

| 方式 | 宣言的 | マウス別 | 結論 |
|---|---|---|---|
| xremap `--mouse` | ◎ | ◎ | 最初に採用したが、スクロールが変わったためやめた (後述) |
| KDE の「追加のボタン」 | ○ (`kcminputrc` を plasma-manager で書く) | ✕ (全マウス共通) | **採用** |
| input-remapper | ✕ (GUI) | ◎ | 不採用 |
| Piper / ratbagd | ✕ (本体に保存) | G300s のみ | 必要になったときだけ使う |

### フォーカスの無いブラウザの操作

- Brave は再生中のメディアを MPRIS (`org.mpris.MediaPlayer2.brave.instance…`) で公開している。
- `playerctl --player=brave play-pause` なら、作業用の Chrome で何か再生していても Brave だけを操作できる。
  メディアキー (`KEY_PLAYPAUSE`) だと、KDE が選んだプレーヤーに送られるので、Chrome が操作されることがある。

## 変更内容

| ファイル | 内容 |
|---|---|
| `home/default.nix` | `home.packages` に `playerctl` を追加 |
| `home/plasma.nix` | `hotkeys.commands."brave-play-pause"`: `Meta+Ctrl+Alt+P` で `playerctl --player=brave play-pause` を実行。`configFile.kcminputrc."ButtonRebinds/Mouse".ExtraButton4 = "Key,Meta+Ctrl+Alt+P"` でマウスボタンをそのキーに置き換える |

`Meta+Ctrl+Alt+P` は、既存の `kglobalshortcutsrc` で使われていないことを確認してから選んだ (`Meta+Alt+P` はパネル間のフォーカス移動で使用中)。

## 経緯: xremap をやめた理由

1. 最初は `hosts/minipc/mouse.nix` を作り、xremap の `mouse = true` と `device.only = [ "ids:0x056e:0x018a" ]` で割り当てた (65ec976)。
   - xremap の `device.only` は名前の部分一致をしないため、USB ID で指定した。
   - vbox の VirtualBox マウス統合を壊さないよう、minipc 専用にした。
2. 適用したら、スクロールの感触が変わった。原因は 2 つあった。
   - xremap の仮想デバイスに高解像度ホイール (`REL_WHEEL_HI_RES`) が無く、IST PRO のなめらかスクロールが消えた。
     (`/proc/bus/input/devices` の `REL=` が、IST PRO は `1943`、xremap は `343`)
   - KDE のマウス別の加速設定 (IST PRO -1.0、G300s -0.8) が仮想デバイスに効かなかった。
     `--mouse` だと `device.only` に関係なく全マウスがつかまれ、G300s も影響を受けた。
3. 1 つめは設定で直せないため、マウスを xremap の対象から外した。`mouse.nix` を削除し、KDE の「追加のボタン」に切り替えた (9ddefb8)。
   xremap はこれまでどおり、キーボードの CapsLock→Ctrl だけを担当する。
4. KDE の割り当ては、ユーザーにシステム設定の GUI で一度設定してもらった。
   保存された `[ButtonRebinds][Mouse]` の値を読んで `home/plasma.nix` に書き写した。

## つまずいた点

- `nix-shell -p libinput` では `libinput` コマンドが入らない (`dev` 出力だけ)。`libinput.bin` を指定する必要がある。
- nix-shell の中で `sudo` を使うと PATH が引き継がれないことがある。`sudo "$(command -v libinput)" debug-events` のようにフルパスで渡す。
- `sudo nixos-rebuild switch` だけ実行して Home Manager を適用していなかったため、最初は動かなかった。
- Home Manager を適用しても、KDE のショートカット管理 (kglobalaccel、KWin 内で動く) は新しいショートカットを読み込まなかった。
  D-Bus の `getComponent plasma-manager-commands.desktop` が「存在しない」を返した。再ログインで解決した。

## 確認結果

- `nix build` で `minipc`・`vbox`・`myHome` がすべて通った。
- 作業用ブラウザにフォーカスがある状態でボタンを押すと、Brave の再生と停止が切り替わることをユーザーが確認した。
- xremap をやめたあと、スクロールが元に戻ったことをユーザーが確認した。

## 今後の作業

- [ ] 必要になったら、ほかの空きボタン (`BTN_FORWARD` / `BTN_BACK` など) に `playerctl --player=brave next` / `previous` を割り当てる。
- [ ] G300s の G6〜G9 を使うなら、まず本体のプロファイルが何を送っているか確認する。OS に届かない場合は Piper で書き換える。
