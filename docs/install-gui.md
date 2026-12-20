# GUI で NixOS をインストールして dotfiles を適用する

ディスクの分割・フォーマット・マウントを GUI に任せ、起動を確認してから普段の設定に切り替える。
標準環境と dotfiles の両方を構築するため、ダウンロード量や所要時間が増える場合がある。

対象は **VirtualBox (`vbox`)** と **MiniPC (`minipc`)**。メイン PC (`main`) は現在 Flake で無効。
ディスク構成を細かく指定したい場合や、初回起動から独自の認証設定を使いたい場合は
[VirtualBox の CLI 手順](install-vbox.md) または [MiniPC の CLI 手順](install-minipc.md) を参照。

## 1. GUI でインストールする

**「ディスクを消去」を選ぶと対象ディスクの全データが消える。** 必要なデータを別媒体にバックアップしておく。
以下は NixOS 専用ディスクに新規インストールする例。デュアルブートや既存パーティションの保持には使わない。

1. [NixOS 公式サイト](https://nixos.org/download/) から x86_64 用の Graphical ISO を入手する。
2. MiniPC は USB メモリから UEFI で起動する。VirtualBox は VM の設定で EFI を有効にし、ISO を光学ドライブにセットして起動する。
3. インストーラーで言語、地域、キーボードを選び、次の項目を設定する。

| 項目 | 選択内容 |
|---|---|
| ログイン名 | `kaka`（Home Manager が `/home/kaka` を使用） |
| コンピューター名 | `vbox` または `minipc` |
| ログイン | パスワードを設定し、自動ログインは無効 |
| デスクトップ | KDE Plasma |
| パーティション | UEFI 表示を確認し、対象ディスクの「ディスクを消去」を選択。既存手順に合わせるなら ext4、スワップなし |

最後の確認画面でディスクの型番・容量と消去対象を再確認してインストールする。
完了したら USB または ISO を外して再起動する。
画面の詳細は [NixOS 公式マニュアル](https://nixos.org/manual/nixos/stable/#sec-installation-graphical) を参照。

## 2. 起動を確認して dotfiles を取得する

`kaka` でログインし、ブラウザでネットワーク接続を確認する。以降はインストール済みの OS の端末で作業する。
Git は一時的に利用し、一般ユーザーでクローンする。

```bash
nix-shell -p git --run 'git clone https://github.com/kakametom/.dotfiles-nixos.git ~/dotfiles-nixos'
cd ~/dotfiles-nixos
```

## 3. インストール先のディスク設定を引き継ぐ

**リポジトリ内の UUID は以前のインストール環境のもの。** そのまま使うと起動できない場合がある。
まず実際の構成と、インストーラーが生成した設定を確認する。

```bash
lsblk -f
findmnt /boot
cat /etc/nixos/hardware-configuration.nix
cat /etc/nixos/configuration.nix
```

- このリポジトリは UEFI と systemd-boot を使う。`/` と `/boot` の UUID、ファイルシステム、スワップが実機と一致することを確認する。
- Flake は `/etc/nixos/configuration.nix` を自動では読み込まない。LUKS の解除設定など起動に必要な設定がこのファイルだけにある場合は、ホスト設定に引き継ぐまで先に進まない。
- リポジトリの `system.stateVersion` と `home.stateVersion` はともに `25.11`。GUI で生成された `system.stateVersion` と異なる場合は、[互換性への影響](https://wiki.nixos.org/wiki/FAQ/stateVersion)を確認してから進む。ISO の版に合わせて機械的に変更しない。

**対象ホストのコマンドだけ**を実行する。元の `/etc/nixos` は復旧用に残しておく。

### VirtualBox

```bash
cp /etc/nixos/hardware-configuration.nix hosts/vbox/
```

手順 5 へ進む。

### MiniPC

```bash
cp /etc/nixos/hardware-configuration.nix hosts/minipc/
```

## 4. MiniPC の YubiKey を登録する

**MiniPC では次の設定で起動すると、SDDM と TTY の両方でパスワードと YubiKey が必須になる。**
登録前に [YubiKey の準備](yubikey.md) を済ませる。ここでは起動中の OS の `/etc/security/u2f_keys` に配置する。

まず YubiKey Bio を挿し、指紋で登録する。

```bash
nix-shell -p pam_u2f --run 'pamu2fcfg -u kaka -o pam://dotfiles-nixos -V > ~/u2f_keys.new'
```

バックアップキーに差し替え、PIN とタッチで登録する。

```bash
nix-shell -p pam_u2f --run 'pamu2fcfg -n -o pam://dotfiles-nixos -N >> ~/u2f_keys.new'
cat ~/u2f_keys.new
```

`kaka:` で始まる 1 行に `+verification` と `+pin` の鍵が両方あることを確認してから配置する。

```bash
sudo install -Dm600 -o root -g root ~/u2f_keys.new /etc/security/u2f_keys
sudo cat /etc/security/u2f_keys
```

配置先にも同じ内容があることを確認する。登録や配置に失敗した場合はここで止める。

## 5. 次回起動用の NixOS 設定を構築する

`~/dotfiles-nixos` で **対象ホストのコマンドを 1 つだけ**実行する。
初回は Flakes をコマンド単位で有効にする。`boot` は次回起動時に新しい設定を反映する。

### VirtualBox

```bash
sudo nixos-rebuild boot --flake .#vbox --option extra-experimental-features 'nix-command flakes'
```

### MiniPC

```bash
sudo nixos-rebuild boot --flake .#minipc --option extra-experimental-features 'nix-command flakes'
```

ビルドが成功したら再起動する。動作確認が済むまで以前の世代は削除しない。

```bash
sudo reboot
```

## 6. ログインして Home Manager を適用する

MiniPC では登録した YubiKey を接続してログインする。KDE とネットワークが使えることを確認し、
`hostname` が選んだホスト名になっていることを確認する。

初回は Git と Home Manager を一時的に利用する。`-b backup` で競合する既存ファイルを退避する。

```bash
cd ~/dotfiles-nixos
nix shell nixpkgs#git nixpkgs#home-manager -c home-manager switch -b backup --flake .#myHome
```

適用後はログアウトして再ログインする。次回からは [README の更新手順](../README.md) を使える。

## 7. Tailscale と秘密情報を設定する

```bash
sudo tailscale up
tailscale status
```

認証用 URL が表示されたらブラウザで認証する。
秘密情報を使う場合は [新しいマシンでの復元](secrets.md#新しいマシンでの復元) に従い、age 鍵を復元して Home Manager を再適用する。

## トラブルシューティング

| 症状 | 対処 |
|---|---|
| ビルドが失敗する | GUI 環境のままネットワーク、作業ディレクトリ、ホスト名、エラー内容を確認し、手順 5 を再実行する。 |
| 起動時に UUID が見つからない | 下記の方法で以前の世代を起動し、手順 3 の UUID とコピー先を確認する。 |
| MiniPC にログインできない | バックアップキーを試す。解決しなければ以前の世代で手順 4 の登録内容と配置先を確認する。 |
| Home Manager が既存の `.backup` と競合する | バックアップの内容を確認し、別名に退避してから手順 6 を再実行する。 |

### GUI インストール直後の世代で起動する

電源投入直後から Space キーを押し続けて systemd-boot のメニューを表示し、dotfiles 適用前の世代を選ぶ。
この選択は今回の起動にだけ有効。原因を修正し、手順 5 を再実行してから再起動する。
以前の世代に戻してもホームディレクトリの変更は元に戻らない。
