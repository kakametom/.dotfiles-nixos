# 秘密情報の管理 (sops-nix / Bitwarden CLI)

- **sops + sops-nix**: `secrets/` 配下のファイルを age で暗号化したままコミットし、
  `home-manager switch` 時に `~/.config/sops-nix/secrets/<name>` へ復号して配置する。
- **Bitwarden CLI (`bw`)**: ターミナルから Bitwarden を使う。age 秘密鍵のバックアップ先にもする。

関連ファイル:

| ファイル | 役割 |
| --- | --- |
| `home/secrets.nix` | sops / age / bitwarden-cli の導入と、復号する秘密の定義 |
| `.sops.yaml` | どのファイルをどの age 公開鍵で暗号化するか |
| `secrets/secrets.yaml` | 暗号化済みの秘密 (コミットしてよい) |
| `~/.config/sops/age/keys.txt` | age 秘密鍵 (**リポジトリに入れない**) |

## age 鍵の作成 (初回のみ)

```sh
mkdir -p ~/.config/sops/age
nix shell nixpkgs#age -c age-keygen -o ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
```

`keys.txt` には複数の鍵を並べて書ける (sops / sops-nix はどれかで復号できればよい)。
サーバー管理用など別の鍵が既にある場合は、**上書きせず追記する**:

```sh
nix shell nixpkgs#age -c age-keygen >> ~/.config/sops/age/keys.txt
```

表示された公開鍵 (`age1...`) を `.sops.yaml` の `keys` に記入する。
`age-keygen -y ~/.config/sops/age/keys.txt` でも公開鍵を確認できる。

### Bitwarden へのバックアップ

鍵を失うと `secrets/` を復号できなくなるため、秘密鍵を Bitwarden にも保存しておく。
`keys.txt` には 2 本の鍵が入っており、それぞれ別アイテム (セキュアメモ) で保存している。

| Bitwarden のアイテム名 | 公開鍵 | 用途 |
| --- | --- | --- |
| `infra/sops/admin` | `age12rd03xctxj74jfqf086k2d8ggfkg5gjqmxrvlyq0znfg039c0stsccpwak` | サーバー管理用 |
| `dotfiles-nixos_age-key` | `age1a0myyq5pqw2zr8cxdvhqrp0qmupkgn94m0sl9utv5gz9gh98a9nqs9alsn` | このリポジトリ (`.sops.yaml`) |

## 新しいマシンでの復元

Bitwarden の 2 アイテムを結合して `~/.config/sops/age/keys.txt` を作り、`hms` を実行する。
秘密鍵がディスクに一瞬でも他人から読める権限で書かれないよう、`umask 077` で作成する。
(bash / zsh / fish どれでもそのまま動く書き方にしてある)

```sh
bw login                                 # 初回のみ
export BW_SESSION="$(bw unlock --raw)"   # fish: set -x BW_SESSION (bw unlock --raw)
bw sync

mkdir -p ~/.config/sops/age
umask 077
# いったん .new に書き出し、確認してから置き換える
bw get notes "infra/sops/admin"       >  ~/.config/sops/age/keys.txt.new
echo                                  >> ~/.config/sops/age/keys.txt.new
bw get notes "dotfiles-nixos_age-key" >> ~/.config/sops/age/keys.txt.new
umask 022
```

確認 (秘密鍵行が 2 本あり、上の表の公開鍵 2 つが出ればよい):

```sh
grep -c '^AGE-SECRET-KEY-' ~/.config/sops/age/keys.txt.new   # → 2
nix shell nixpkgs#age -c age-keygen -y ~/.config/sops/age/keys.txt.new
```

問題なければ配置して適用する:

```sh
mv ~/.config/sops/age/keys.txt.new ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
sops -d secrets/secrets.yaml   # 復号できることを確認
hms
```

補足:
- アイテム間の空行や `# created:` などのコメント行は age が無視するので、そのまま結合してよい。
- 名前が部分一致するアイテムが複数あると `bw get` は "More than one result" で失敗する。
  その場合は `bw list items --search dotfiles-nixos_age-key` の JSON 出力から `id` を調べ、
  `bw get notes <id>` で取得する。
- メモではなくパスワード欄に保存した場合は `bw get notes` を `bw get password` に置き換える。
- 作業が終わったら `bw lock` して `BW_SESSION` を消す。

## 秘密の追加・編集

1. `sops secrets/secrets.yaml` で編集する (エディタ上は平文、保存時に暗号化される)。
   ```yaml
   github_token: ghp_xxx
   ```
2. `home/secrets.nix` に定義を追加する。
   ```nix
   sops.secrets.github_token = { };
   # 配置先を変えたい場合
   # sops.secrets.github_token.path = "${config.home.homeDirectory}/.config/foo/token";
   ```
3. `hms` で適用。`~/.config/sops-nix/secrets/github_token` に復号される。

## 鍵の追加・交換

`.sops.yaml` の公開鍵を変更したら、既存ファイルを再暗号化する。

```sh
sops updatekeys secrets/secrets.yaml
```

## Bitwarden CLI の基本

```sh
bw login                                 # 初回ログイン
export BW_SESSION="$(bw unlock --raw)"   # fish: set -x BW_SESSION (bw unlock --raw)
bw sync                                  # 保管庫を同期
bw list items --search github
bw get password github.com
bw lock
```

## トラブルシュート

- 復号サービスの状態: `systemctl --user status sops-nix.service`
- 手動復号の確認: `sops -d secrets/secrets.yaml`

### 秘密を全部消したのに、復号済みのファイルが残る

`sops.secrets` が空になると、sops-nix は `sops-nix.service` を作らない。
復号処理が動かないため、前の世代で復号したファイルがそのまま残る。

- 復号済みの秘密は `~/.config/sops-nix/secrets` (リンク) → `/run/user/<UID>/secrets.d/<世代番号>/` にある。
- `/run/user/<UID>` はメモリ上の領域なので、再起動 (または完全なログアウト) で消える。
- 秘密を 1 つ以上定義して `hms` すれば、サービスが作り直され、リンクも新しい世代に置き換わる。

すぐに消したい場合は、リンクと参照先の世代ディレクトリを削除する。
`secrets.d/age-keys.txt` は sops-nix が使う鍵ファイルなので残す。

```sh
readlink ~/.config/sops-nix/secrets       # 例: /run/user/1000/secrets.d/2
rm -rf "$(readlink ~/.config/sops-nix/secrets)"
rm ~/.config/sops-nix/secrets
```
