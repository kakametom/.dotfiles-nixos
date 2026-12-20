# AI エージェントの作業をワークツリーで行うルールを追加

AI エージェント (Claude Code / Codex) がファイルを変更するときは、git worktree を使って作業するようにした。
そのためのルールを `AGENTS.md` に「Worktrees」セクションとして追加した (PR #21)。

## 背景

- これまで AI は、main のチェックアウト (`~/dotfiles-nixos`) で直接作業していた。
- ユーザーの依頼は「AI への指示でワークツリーを活用してほしい」。
- `AGENTS.md` は Claude Code (`CLAUDE.md` の `@AGENTS.md` 経由) と Codex の両方が読む。ここにルールを書けば、どちらにも効く。

## 決めたこと

ユーザーに 2 点を確認した。

| 項目 | 選択肢 | 決定 |
|---|---|---|
| どんなときに使うか | 常に / 並行作業のときだけ / `docs/ai-logs/` 以外は常に | **`docs/ai-logs/` 以外は常に** |
| どこに作るか | リポジトリの隣 / `.claude/worktrees/` | **リポジトリの隣** (`../dotfiles-nixos-worktrees/`) |

- `docs/ai-logs/` だけの変更を例外にしたのは、既存のルールでそれだけは main に直接 push してよいことになっているから。
- リポジトリの隣を選んだのは、Claude Code と Codex で同じ場所を使えるから。
  `.claude/worktrees/` は Claude Code の標準の場所 (`.gitignore` で除外済み) だが、Codex からは使いにくい。

## 変更内容

| ファイル | 内容 |
|---|---|
| `AGENTS.md` | 「Worktrees」セクションを「Git Workflow」の前に追加 |

追加したルール:

- `docs/ai-logs/` 以外を変更する作業は、新しいブランチと専用のワークツリーで行う。main のチェックアウトは、変更のない `main` のまま保つ。
- `docs/ai-logs/` だけを変更する作業は、main のチェックアウトで直接行ってよい。
- 作成場所は `../dotfiles-nixos-worktrees/<ブランチ名の / を - に置き換えた名前>`。
- `git worktree add -b <branch> <path> origin/main` で作ると、upstream が `origin/main` になる。
  うっかり main に push しないよう、作成直後に `git branch --unset-upstream` で外す。
- 編集・検証 (`nix eval` / `nix build`)・コミットはワークツリーの中で行う。
  flake は git が管理しているファイルしか見ないので、新しいファイルは評価の前に `git add` する。
- 作業を始める前に `git worktree list` で確認し、同じタスクのワークツリーがあればそれを使う。
- マージ後や作業をやめたときは、`git worktree remove` でワークツリーを消し、ブランチも削除する。
  未コミットの変更が残っている場合は、ユーザーに確認してから消す。

## 経緯

1. 追加するルールに従い、この変更自体もワークツリー
   `../dotfiles-nixos-worktrees/docs-agents-worktree` (ブランチ `docs/agents-worktree`) で作業した。
2. ユーザーの了承を得て push し、PR #21 を作成した。
3. ユーザーがマージした (マージコミット `9a9f2f5`)。
4. ローカルの main を更新し、ワークツリーとローカルブランチを削除した。
   空になった `../dotfiles-nixos-worktrees/` も削除した (次に `git worktree add` したときに作り直される)。
   リモートのブランチはマージ時に削除済みだった。

## 補足

- Claude Code のサブエージェントを `isolation: "worktree"` で起動した場合は、Claude Code の標準の場所 (`.claude/worktrees/`) が使われる。
  `AGENTS.md` のルールは、AI が自分で `git worktree add` するときの決まり。
- GitHub で squash merge すると、`git branch -d` は「マージされていない」と判断して削除を拒否する。そのときは `-D` を使う。
