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

```sh
bw login                 # 初回のみ
export BW_SESSION="$(bw unlock --raw)"
# Web Vault / アプリから「セキュアメモ」として keys.txt の中身を保存するのが簡単
```

## 新しいマシンでの復元

Bitwarden から秘密鍵を取り出し、`~/.config/sops/age/keys.txt` に置いてから `hms` を実行する。

```sh
mkdir -p ~/.config/sops/age
# セキュアメモの名前を "sops age key" にした場合
bw get notes "sops age key" >> ~/.config/sops/age/keys.txt   # 既存の鍵を消さないよう追記
chmod 600 ~/.config/sops/age/keys.txt
```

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

`secrets.example` は動作確認用のダミーなので、実際の秘密を追加したら
`secrets/secrets.yaml` と `home/secrets.nix` の両方から削除してよい。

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
