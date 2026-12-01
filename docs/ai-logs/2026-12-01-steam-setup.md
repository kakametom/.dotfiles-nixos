# Steam 環境の構築メモ

minipc と main で Steam を使えるようにした記録。対象ホストの決め方、追加機能の取捨、確認結果をまとめる。

## 前提(変更前の状態)

Steam に必要な下回りは両ホストとも設定済みだったため、Steam 本体と周辺設定を足すだけで済んだ。

| 項目 | minipc | main |
|---|---|---|
| GPU | Radeon 780M(`amdgpu`) | RTX 3060 Ti(`nvidia`、プロプライエタリ) |
| `hardware.graphics.enable32Bit` | 有効 | 有効 |
| `nixpkgs.config.allowUnfree` | 有効(`hosts/common/nix.nix`) | 同左 |
| flake での状態 | 有効 | コメントアウト中(hardware-configuration 未作成) |

## 決定

### 対象ホスト

minipc と main で有効にし、vbox(検証用 VM)には入れない。

`hosts/common/steam.nix` を作り、`hosts/common/default.nix` ではなく各ホストの `default.nix` から読み込む。
vbox を外すために `yubikey.nix` と同じ方式にした。

### 入れたもの

| 機能 | 設定 | 用途 |
|---|---|---|
| Steam | `programs.steam.enable` | 本体。32bit ライブラリやコントローラー用 udev ルール(`hardware.steam-hardware`)も自動で入る |
| Proton-GE | `programs.steam.extraCompatPackages = [ pkgs.proton-ge-bin ]` | 公式 Proton で動かないゲーム用 |
| GameMode | `programs.gamemode.enable` | ゲーム起動時に CPU ガバナー等を最適化 |
| Gamescope | `programs.gamescope.enable` | 後から追加。下の「ウィンドウサイズ変更でクリック判定がずれる」を参照 |

### 入れなかったもの

| 機能 | 理由 |
|---|---|
| Remote Play / LAN 転送のポート開放 | AGENTS.md の「firewall を緩めない」方針のため。`openFirewall = false` を明示した |

追加機能の質問にはユーザーの回答がなかったため、Proton-GE と GameMode は Claude の判断で入れた。
どちらもネットワークを開放しない。

## 変更したファイル

- `hosts/common/steam.nix`(新規)
- `hosts/minipc/default.nix` / `hosts/main/default.nix`: `steam.nix` を imports に追加
- `README.md`: 「Steam」の節を追加(Proton-GE の選び方、GameMode の起動オプション)

## 確認結果(実機適用前)

- `nix build .#nixosConfigurations.minipc.config.system.build.toplevel`: 成功
- `nix build .#nixosConfigurations.vbox.config.system.build.toplevel`: 成功
- `programs.steam.enable`: minipc は `true`、vbox は `false`
- main は flake でコメントアウト中のためビルドしていない

## 今後の作業

1. [x] minipc に `sudo nixos-rebuild switch --flake .#minipc` で反映する。
2. [x] Steam にログインし、ゲームを 1 本起動して Proton で動くことを確かめる。
3. [ ] 起動オプションに `gamemoderun %command%` を指定し、`gamemoded -s` で GameMode が働いていることを確かめる。
4. [ ] main を flake で有効化したら、NVIDIA 環境でも同様に確認する。

## 追記: 「魔法使いの夜」(WITCH ON THE HOLY NIGHT, AppID 2052410)が英語で表示される問題

Steam の表示言語は日本語なのに、ゲーム内が英語になった。ゲーム内にもプロパティにも言語の設定項目が無い。
NixOS 側の設定の問題ではなかった(ホストも Steam Runtime のコンテナ内も `ja_JP.UTF-8` で、日本語ロケールもある)。

### 原因

ゲームは初回起動時の言語を `Witch.gdb`(ゲームフォルダ直下、暗号化された設定ファイル)に保存し、以後はそれを使う。
このファイルは Steam クラウドの同期対象のため、再インストールしても英語のまま戻ってくる。

初回起動が英語になったのは、インストール時に Steam の表示言語が英語だったため。経路は次のとおり。

1. Steam はインストール時の表示言語をこのゲームの言語として記録する。
   記録先は `steamapps/appmanifest_2052410.acf` の `language` と、`userdata/<ID>/config/localconfig.vdf` の `UserAppConfig`(16 進で書かれたバイナリ KeyValues)。
2. Proton は起動時にこのゲームの言語を見て、Wine のロケールを上書きする(`lsteamclient` の `setup_steam_registry`)。
   起動オプションで `LANG` を指定しても無視される。環境変数で止める方法も無い。
3. Wine のロケールが `en-US` になり、初回起動のゲームが英語を選んで `Witch.gdb` に保存した。

このゲームは全言語が 1 つのデポットにまとまっているため、プロパティに言語の項目が出ない。
Steam の表示言語を後から変えても、1 の記録は変わらない。

### 調査の経緯

| 試したこと | 結果 | 分かったこと |
|---|---|---|
| 起動オプション `LANG=ja_JP.UTF-8 LC_MESSAGES=ja_JP.UTF-8 PROTON_LOG=1 %command%` | 英語のまま | ログに `Game language "english", defaulting LC_CTYPE / LC_MESSAGES to en_US.UTF-8.` |
| アンインストールして再インストール | 英語のまま | `localconfig.vdf` の `UserAppConfig` が残り、`english` が引き継がれた |
| Steam を終了し、acf と `UserAppConfig` を `japanese` に書き換え | 英語のまま | Wine のロケールは `ja-JP` になった(`pfx/user.reg`) |
| クラウドをオフにし、`UserData`(セーブ)を退避 | 英語のまま | セーブデータは無関係 |
| `WINEDEBUG=+steamclient` で起動 | — | ゲームは Steam API に言語を問い合わせていない。appinfo でクラウド同期対象に `Witch.gdb` があると判明 |
| `Witch.gdb` を退避して起動 | **日本語になった** | 言語は `Witch.gdb` に保存されている |

最初の再インストールは不要だった(Claude の判断ミス)。

### 次に同じことが起きたら

1. Steam を終了し、appmanifest と `UserAppConfig` の `language` を `japanese` にする。
   `UserAppConfig` の値は `00 internal 00 01 language 00 <言語> 00 08 08` の 16 進表記。
2. ゲームのクラウド同期をオフにして、`Witch.gdb` を退避してから起動する。
3. クラウドをオンに戻し、同期の衝突を聞かれたら「ローカル」を選ぶ。

先に Steam の表示言語を日本語にしてからインストールすれば、そもそも起きない。

## 追記: ウィンドウサイズ変更でクリック判定がずれる(魔法使いの夜)

### 症状

- ウィンドウ表示でカーソルをウィンドウの外に出すと文字が消え、戻すとすぐ表示される。
- クリック判定が、見た目より 15cm ほど右にずれる。

### 原因

ウィンドウの大きさをマウスで変えると、描画は新しい大きさに追従するが、ゲームの入力判定は元の大きさのまま残る(ゲーム側の挙動)。
文字が消える現象も、判定上カーソルがウィンドウ外にあると見なされたためと考えられる。

最初はモニターごとのスケール違い(DP-10: 1.5、DP-9: 1.25、XWayland は `[Xwayland] Scale=1.5`)を疑った。
しかし `PROTON_ENABLE_WAYLAND=1`(XWayland を通さない)でも再現したため、主因ではなかった。

### 試したこと

| 方法 | 結果 |
|---|---|
| フルスクリーン(Alt+Enter)にしてから戻す | 判定は直るが、ウィンドウが起動時の大きさに戻り小さい |
| ゲーム内の設定 | スクリーンモード(フル / ウィンドウ)しか無い |
| Gamescope | **解決**。ウィンドウの大きさを変えても判定がずれない |

### 対処

`hosts/common/steam.nix` に `programs.gamescope.enable = true;` を追加し、起動オプションを次にした(ゲーム側はウィンドウモード)。

```
gamescope -w 1920 -h 1080 -W 2560 -H 1440 -- %command%
```

- ゲームには固定解像度(`-w`/`-h`)で描かせ、Gamescope がウィンドウ(`-W`/`-H`)へ拡大する。ゲームから見た解像度は変わらないので判定がずれない。
- 調査で入れた `PROTON_ENABLE_WAYLAND=1`、`PROTON_LOG=1`、`WINEDEBUG=+steamclient`、`LANG=...` は外した。
- `switch` 後、再起動は不要だった(Steam の再起動だけ必要)。

## 後片付け

- [x] 起動オプションの `PROTON_LOG=1 WINEDEBUG=+steamclient` を消す。
- [x] `~/steam-2052410.log`(最終的に約 109MB)を消す。
- [x] クラウド同期をオンに戻す(衝突時は「ローカル」を選ぶ)。
- [ ] 問題が無ければ、バックアップ `~/.local/share/Steam/backup-lang-20261201211325` を消す。
