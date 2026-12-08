# sops-nix (Home Manager) と Bitwarden CLI の導入

トークンや API キーなどの秘密を、暗号化したままこのリポジトリで管理できるようにした。
あわせて、Bitwarden をターミナルから使えるよう `bitwarden-cli` (`bw`) を入れた。

## 背景

- dotfiles に秘密を置く手段がなかった。
- 秘密は暗号化してコミットし、`home-manager switch` で自動的に復号・配置したい。
- 復号に使う age 秘密鍵のバックアップ先として、Bitwarden を使いたい。

## 決めたこと

| 項目 | 決定 | 理由 |
|---|---|---|
| sops の範囲 | sops-nix を Home Manager に組み込み、CLI (`sops` / `age`) も入れる | 今はユーザー単位の秘密だけ扱う。NixOS 側 (`hosts/`) は変更しない |
| age 鍵 | このリポジトリ専用の鍵を新規作成 | サーバー管理用の既存の鍵と用途を分ける |
| Bitwarden CLI | 公式の `bitwarden-cli` (`bw`) | ユーザーの選択 |
| 初期の秘密 | 動作確認用のダミー `example` だけ | 実際の秘密は後からユーザーが追加する |

## 変更内容

| ファイル | 内容 |
|---|---|
| `flake.nix` / `flake.lock` | input に `sops-nix` (nixpkgs は follows) を追加し、`myHome` に `homeManagerModules.sops` を組み込んだ。ほかの input は更新していない |
| `home/secrets.nix` | `sops` / `age` / `bitwarden-cli` を追加。`age.keyFile` に `~/.config/sops/age/keys.txt`、`defaultSopsFile` に `secrets/secrets.yaml` を設定し、`secrets.example` を定義 |
| `home/default.nix` | `./secrets.nix` を imports に追加 |
| `.sops.yaml` | `secrets/` 配下を新しい鍵 (`age1a0my…`) で暗号化するルール |
| `secrets/secrets.yaml` | 暗号化した `example: hello` |
| `docs/secrets.md` | 鍵の作成、Bitwarden へのバックアップと復元、秘密の追加、`bw` の基本的な使い方 |
| `README.md` | 構成図と docs へのリンクを追加 |

復号した秘密は、systemd user サービス `sops-nix.service` が `~/.config/sops-nix/secrets/<name>` に置く。

## age 鍵の扱い

- `~/.config/sops/age/keys.txt` には、サーバー管理用の既存の鍵と、このリポジトリ用の新しい鍵の 2 本が入っている。
  sops / sops-nix は、1 つのファイルの複数の鍵をそのまま扱える。
- 秘密鍵はユーザーが手元で作成した。Claude は公開鍵のコメント行と、秘密鍵の行数だけを確認した。
- Bitwarden には、鍵ごとに別アイテム (セキュアメモ) で保存している。

| アイテム名 | 用途 |
|---|---|
| `infra/sops/admin` | サーバー管理用 (既存) |
| `dotfiles-nixos_age-key` | このリポジトリ用 (新規) |

- 新しいマシンでは、2 つのアイテムをつないで `keys.txt` を作る。手順は `docs/secrets.md` に書いた。
  `umask 077` で `keys.txt.new` に書き出し、鍵が 2 本あることを確認してから置き換える。
- 当初の docs は `keys.txt` を上書きする手順だったが、既存の鍵が消えるため追記する形に直した。

## 確認結果

- `sops decrypt secrets/secrets.yaml` で `example: hello` に戻ることを確認した。
- `nix build` で `myHome`・`vbox`・`minipc` がすべて通った。
- 使い捨ての鍵 2 本を結合したファイルで、次のことを試した。
  - 空行やコメント行が入っていても、`age-keygen -y` が両方の公開鍵を出す。
  - 2 本目の鍵で暗号化したものも復号できる。
- コミットに秘密鍵 (`AGE-SECRET-KEY-…`) が入っていないことを確認した。

## 今後の作業

- [x] `hms` で適用し、`cat ~/.config/sops-nix/secrets/example` で `hello` が出ることを確かめる。
- [x] `systemctl --user status sops-nix.service` が成功していることを確かめる。
  (minipc で確認。oneshot サービスのため `inactive (dead)` だが `status=0/SUCCESS` で正常)
- [x] ダミーの `example` を `secrets/secrets.yaml` と `home/secrets.nix` から消す。
  (実際の秘密を入れる前に削除した。`secrets/secrets.yaml` は空の `{}` を暗号化したもので、`sops secrets/secrets.yaml` でそのまま追記できる)
- [ ] 必要になったら、NixOS 側 (`hosts/`) への sops-nix の導入を検討する。

## 追記: ダミー削除後に復号済みファイルが残った件

ダミーを消して `hms` したあとも、`~/.config/sops-nix/secrets/example` が残っていた。

- 原因: `sops.secrets` が空だと、sops-nix の Home Manager モジュールは `sops-nix.service` を作らない。
  `~/.config/systemd/user/sops-nix.service` が無くなり、新しい世代では復号処理が一度も動いていなかった。
  そのため、前の世代 (`/run/user/1000/secrets.d/2`) とそこを指すリンク `~/.config/sops-nix/secrets` が残った。
- 確認: 現在の Home Manager 世代 (48) と main のビルド結果が同じストアパスで、設定自体は反映済みだった。
- 対応: ユーザーの了承を得て、リンクと `/run/user/1000/secrets.d/2` を削除した。
  `secrets.d/age-keys.txt` は sops-nix が使う鍵ファイルなので残した。
- 実害: 中身はダミーの `hello` だけ。`/run/user` はメモリ上の領域なので、再起動でも消える。
- 同じ状況の対処法を `docs/secrets.md` の「トラブルシュート」に追記した。
