# check-push フックのすり抜けの調査と修正

「ai-logs だけ直接 push を許可しているのに、ほかの作業も直接 push されている気配がある」という指摘を受けて調査した。
フックに、commit と push を 1 回のコマンドでまとめて実行するとすり抜ける穴があったので塞いだ。
あわせて、push 先が main のときは確認ダイアログで明示するようにした。

運用ルールは変えていない。`docs/ai-logs/` 以外を含む push も、ユーザーの許可があれば main に直接 push してよい(`AGENTS.md` の Git Workflow)。

## 調査

### 対象

ルールとフックを入れた `ebee794`(2026-12-01 22:06)以降に main へ直接 push されたコミットを調べた。
`git log --first-parent main` と、リモート追跡ブランチ `origin/main` の reflog(`update by push` の行)を突き合わせた。

| コミット | 変更ファイル | push 日時 | push した主体 |
|---|---|---|---|
| `4d4aba6`、`5f7bdfc` | `docs/ai-logs/` のみ | 12/01、12/09 | ルール通り |
| `970e166` flake.lock 更新 | `flake.lock` | 12/06 19:44 | 不明(手動と思われる) |
| `b3b2a0e` nvim を既定のエディタに | `home/nvim.nix` | 12/09 02:39 | Claude Code |

ほかの作業(PR #8〜#11)は PR 経由だった。

### `b3b2a0e`: フックをすり抜けていた

- Claude Code のトランスクリプト(`~/.claude/projects/-home-kaka-dotfiles-nixos/`)で、push 時刻のセッションを確認した。
- ユーザーは「コミットしてpushして」と指示しており、ルール上の確認は済んでいた。
- ただし Claude は `git add … && git commit … && git push origin main` を 1 回の Bash 呼び出しで実行していた。
- フックはコマンドの実行前に `git diff <上流>..HEAD` で未 push のコミットを調べる。
  その時点ではまだコミットが作られていないので差分は空になり、確認ダイアログを出さずに通していた。
- 指示が無くても同じようにすり抜けるので、フックの穴と判断した。

### `970e166`: 手動 push と思われる

- 該当時刻の Claude Code のトランスクリプトも、Codex のセッション(`~/.codex/sessions/`)も無かった。
- コミットメッセージに `Co-Authored-By` が無い。
- 手動の `git push` なら、Claude Code のフックは関係しない。

## 修正(`.claude/hooks/check-push.sh`)

### commit を含むコマンドでは未コミットの変更も調べる

- コマンドに `git commit` も含まれる場合は、`git status --porcelain --untracked-files=all` の結果も対象にする。
  ステージ済み・未ステージ・未追跡のファイルが含まれる。リネームは変更後のパスを使う。
- その中に `docs/ai-logs/` 以外のファイルがあれば `ask` を返す。
- 何がコミットされるかをコマンドの文字列から正確には判断できないので、安全側に倒している。
  ai-logs だけをコミットする場合でも、ほかのファイルに未コミットの変更が残っていれば確認を求める。
- push だけのコマンドでは、未コミットの変更は送られないので、従来通り未 push のコミットだけを調べる。

### push 先が main なら明示する

確認を求めるときは、理由欄の先頭に `【push 先: main (直接 push)】` を付ける。次の場合に main と判定する。

- コマンドで push 先に main を指定している(`main`、`HEAD:main`、`refs/heads/main` など、`:` より後ろで判定)。
- push 先を指定していない(`git push`、`git push origin`)うえで、今いるブランチが main。

push 先をコマンドの文字列から判定できない書き方(git の設定やエイリアスで送り先を決めている場合など)は見逃す可能性がある。
ai-logs だけの push は従来通り確認なしで通るので、この表示も出ない。

## 確認結果

フックに入力 JSON を直接渡して試した。未 push のコミットを作るため、使い捨てのクローンを使った。

| コマンド | 結果 |
|---|---|
| main 上で `git push` / `git push origin` | 【push 先: main】付きで確認 |
| `git push origin main`、`git push -u origin HEAD:main`、`git push origin main 2>&1 \| tail -3` | 【push 先: main】付きで確認 |
| `git push origin feature-x`、`git push --force-with-lease origin fix`、`feat` ブランチ上で `git push` | 確認(main の表示なし) |
| 未コミットの変更を残して `git add -A && git commit … && git push` | 確認(以前はすり抜けていた) |
| 未 push のコミットが無い、または ai-logs だけ | 確認なし |
| push 以外のコマンド | 何もしない |

修正は `b9ece4b` として main に push した。最初の push は拒否された。
調査中に PR #12(`AGENTS.md` への追記)がマージされていたためで、その上にリベースしてから push し直した。

## 残っている課題

- 手動の `git push` や Codex など、Claude Code 以外からの push はこのフックでは防げない。
  防ぎたい場合は GitHub のブランチ保護が必要だが、そうすると ai-logs の直接 push もできなくなる。
- 「ai-logs 以外は必ず PR 経由」にする案(`AGENTS.md` を書き換え、フックは main への push を `deny` にする)は見送った。
- [ ] 次に ai-logs 以外を含むコミットを main に push するとき、確認ダイアログに【push 先: main】が出ることを確かめる。
