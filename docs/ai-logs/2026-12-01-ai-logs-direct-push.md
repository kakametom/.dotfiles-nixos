# ai-logs のみのコミットを直接 push する運用への変更

`docs/ai-logs/` だけを変更したコミットは、確認なしで main に直接 push する運用にした。
あわせて、ルールを守るための Claude Code のフックを追加した。

## 背景

- これまでは、push のたびにユーザーの指示を待っていた。
- ai-logs は作業記録なので、レビューを挟む必要が薄い。
- 設定ファイル(`hosts/`、`home/` など)の変更は、従来どおり確認してから push したい。

## 変更内容

### `CLAUDE.md` の修正

中身が `@CLAUDE.md`(自分自身の読み込み)になっていたため、`@AGENTS.md` に直した。
これまで Claude Code は `AGENTS.md` を自動で読み込んでいなかった。

### `AGENTS.md` に「Git Workflow」を追加

- `docs/ai-logs/` 配下だけを変更したコミットは、確認なしで main に直接 push してよい。
- それ以外のファイルを含むコミットは、push 前にユーザーに確認する。
- push では未送信のコミットがすべて送られる。そのため、未 push のコミットに ai-logs 以外の変更が 1 つでもあれば確認する。
- Claude Code では、下記のフックがこのルールを強制する。

`AGENTS.md` は Codex などほかのエージェントも読むが、同じ運用で問題ないため、ここに書いた。

### Claude Code のフック

`AGENTS.md` のルールは Claude への指示にすぎない。見落としても止まるよう、フックでも確認する。
必須ではなかったが、仕組みを見返せるよう設定した。

| ファイル | 内容 |
|---|---|
| `.claude/settings.json` | Bash ツールの実行前(`PreToolUse`)に `check-push.sh` を呼ぶ |
| `.claude/hooks/check-push.sh` | フック本体 |

`check-push.sh` の動作:

1. コマンドに `git push` が含まれなければ何もしない。
2. 上流ブランチ(無ければ `origin/main`)と `HEAD` の差分のファイルを列挙する。
3. `docs/ai-logs/` 以外のファイルがあれば、`permissionDecision: "ask"` を返す。
   Claude が push しようとしても確認ダイアログが出て、ユーザーの承認待ちになる。

実装上の注意:

- この環境には `jq` が無い。そのため、入力 JSON は文字列のまま正規表現で検査し、出力 JSON は `printf` で組み立てている。
- フックは Claude Code 本体が実行する。Codex など、ほかのエージェントには効かない。

### `.gitignore`

これまで `.claude` を丸ごと無視していた。共有する設定とフックだけを管理対象にした。

```
.claude/*
!.claude/settings.json
!.claude/hooks/
```

`settings.local.json` など、ほかのローカル設定は引き続き無視される。

## 確認結果

- フックに入力 JSON を直接渡して試した。`ls` では何も出力しない。
  `git push` では、ai-logs 以外のファイル(`README.md`、`hosts/common/steam.nix`)を挙げて `ask` を返した。
- `.claude/settings.json` が JSON として正しく読めることを確認した(`nix eval` の `builtins.fromJSON`)。
- 変更を push したときは、確認ダイアログが出なかった。
  セッション開始時に `.claude/` が無かったため、フックが読み込まれていなかったと考えられる。

## 今後の作業

- [ ] Claude Code を再起動するか `/hooks` を開き、フックを読み込ませる。
- [ ] ai-logs 以外を含むコミットの push で、確認ダイアログが出ることを確かめる。
