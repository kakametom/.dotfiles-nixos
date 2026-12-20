# dotfiles-nixos

NixOS + Home Manager によるシステム設定の管理リポジトリ。

## 構成

```
.
├── flake.nix              # Nix Flake エントリポイント
├── hosts/
│   ├── common/            # 全ホスト共通設定 (nix, boot, desktop, flatpak, xremap 等)
│   ├── vbox/              # VirtualBox VM
│   ├── minipc/            # MiniPC (AMD Ryzen 7 8745H + Radeon 780M)
│   └── main/              # メインPC (Intel i7-2700 + RTX 3060 Ti)
├── home/
│   ├── default.nix        # Home Manager メイン設定
│   ├── git.nix            # Git 設定
│   ├── fish.nix           # Fish シェル設定 (メインシェル)
│   ├── plasma.nix         # KDE Plasma 設定 (plasma-manager)
│   ├── secrets.nix        # sops-nix / Bitwarden CLI
│   └── nvim/              # Neovim 設定
├── secrets/
│   └── secrets.yaml       # sops で暗号化した秘密 (.sops.yaml で鍵を指定)
├── docs/
│   ├── install-gui.md     # GUI インストール手順（VirtualBox・MiniPC 共通）
│   ├── install-vbox.md    # VirtualBox インストール手順
│   ├── install-minipc.md  # MiniPC インストール手順
│   ├── install-main.md    # メインPC インストール手順
│   └── secrets.md         # 秘密情報の管理 (sops / age / Bitwarden)
└── scripts/
    └── font-ls.sh         # フォント一覧スクリプト
```

## 新規マシンへのインストール手順

### GUI で手軽にインストール

[VirtualBox・MiniPC 共通の GUI 手順](docs/install-gui.md) では、ディスクの分割をインストーラーに任せ、初回起動後に dotfiles を適用する。

### CLI でディスク構成を指定してインストール

- [VirtualBox VM](docs/install-vbox.md)
- [MiniPC (AMD Ryzen 7 8745H + Radeon 780M)](docs/install-minipc.md)
- [メインPC (Intel i7-2700 + RTX 3060 Ti)](docs/install-main.md)

### 関連ドキュメント

- [OBS / Google Meet カメラ構成](docs/obs-google-meet-camera.md)
- [YubiKey / PAM U2F](docs/yubikey.md)
- [秘密情報の管理 (sops-nix / Bitwarden CLI)](docs/secrets.md)

---

## 使い方

### NixOS システムの再ビルド

```bash
# カレントディレクトリが dotfiles の場合
sudo nixos-rebuild switch --flake .#vbox
sudo nixos-rebuild switch --flake .#minipc
# main は hosts/main/hardware-configuration.nix を追加し、
# flake.nix のコメントを外すまで使用できない
# sudo nixos-rebuild switch --flake .#main

# パスを直接指定する場合
sudo nixos-rebuild switch --flake ~/dotfiles-nixos#vbox
```

### Home Manager の適用

```bash
home-manager switch --flake .#myHome
```

### 古い世代の削除（実行後に再ビルド）
```bash
sudo nix-collect-garbage -d
```

### flake 入力の更新

`nix flake update` は `flake.lock` に記録された全入力（`nixpkgs`, `home-manager`, `xremap`, `plasma-manager`, `nix-flatpak`）を最新コミットに更新する。NixOS・Home Manager 本体に加え、これらが依存するパッケージ集合（nixpkgs）もまとめて更新対象になる。

```bash
# 全入力を更新
nix flake update

# 特定の入力だけ更新したい場合
nix flake update nixpkgs
nix flake update home-manager
```

`flake.lock` が更新されるだけで、実際にシステムへ反映するには前述の `nixos-rebuild switch` / `home-manager switch` を別途実行する必要がある。

## UpNote

nixpkgs 未対応のため AppImage を手動配置する:

1. https://getupnote.com から AppImage をダウンロード
2. `~/Applications/UpNote.AppImage` に配置
3. `upnote` コマンドまたはアプリメニューから起動（ラッパーは home/default.nix で定義）

## Steam

minipc / main で有効（`hosts/common/steam.nix`）。vbox には入れていない。

- Proton-GE: ゲームのプロパティ → 互換性 → 「GE-Proton」を選択
- GameMode: ゲームの起動オプションに `gamemoderun %command%` を指定（動作確認は `gamemoded -s`）
- Gamescope: ゲームを固定解像度で描かせ、ウィンドウへ拡大表示する。ウィンドウサイズを変えるとクリック判定がずれるゲーム向け
  - 起動オプション例: `gamescope -w 1920 -h 1080 -W 2560 -H 1440 -- %command%`（`-w`/`-h` がゲームの解像度、`-W`/`-H` がウィンドウの大きさ）
  - ゲーム側はウィンドウモードにする。`PROTON_ENABLE_WAYLAND=1` とは併用しない
- Remote Play / LAN 転送用のポートは開放していない

## claude-code / codex / Antigravity CLI

アップストリームの更新頻度（ほぼ毎日、日によっては複数回）が Nix のビルド/switch
サイクルに追いつかず、かつ nixpkgs 側パッケージはストアが読み取り専用のため
ツール本体の自己更新機能を無効化してしまう。そのため Nix 管理から外し、公式の
セルフアップデート対応ネイティブインストーラで手動管理する:

- claude-code: https://claude.ai/install.sh （`curl -fsSL https://claude.ai/install.sh | bash`）
- codex: https://chatgpt.com/codex/install.sh （`curl -fsSL https://chatgpt.com/codex/install.sh | sh`）
- Antigravity CLI (`agy`): https://antigravity.google/cli/install.sh （`curl -fsSL https://antigravity.google/cli/install.sh | bash`）

いずれも `~/.local/bin` にインストールされる想定で、home/default.nix の
`home.sessionPath` で PATH に追加済み。更新は各ツールの自己更新コマンド
（`claude update` など）に任せる。`agy` は通常の起動時にバックグラウンドで
自己更新される。インストーラは最後に `agy install` でシェル設定を試みるが、
シェルの設定ファイルは Home Manager 管理（読み取り専用）のため反映されなくてよい
（PATH は上記で設定済み）。

## 依存関係

- [nixos-unstable](https://github.com/NixOS/nixpkgs/tree/nixos-unstable)
- [home-manager](https://github.com/nix-community/home-manager)
- [xremap](https://github.com/xremap/nix-flake)
- [plasma-manager](https://github.com/nix-community/plasma-manager)
- [nix-flatpak](https://github.com/gmodena/nix-flatpak)
