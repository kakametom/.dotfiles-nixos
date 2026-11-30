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

### 入れなかったもの

| 機能 | 理由 |
|---|---|
| Remote Play / LAN 転送のポート開放 | AGENTS.md の「firewall を緩めない」方針のため。`openFirewall = false` を明示した |
| Gamescope | 今は不要。必要になったら追加する |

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

1. [ ] minipc に `sudo nixos-rebuild switch --flake .#minipc` で反映する。
2. [ ] Steam にログインし、ゲームを 1 本起動して Proton で動くことを確かめる。
3. [ ] 起動オプションに `gamemoderun %command%` を指定し、`gamemoded -s` で GameMode が働いていることを確かめる。
4. [ ] main を flake で有効化したら、NVIDIA 環境でも同様に確認する。
