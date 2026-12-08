#!/usr/bin/env bash
# PreToolUse フック: git push の前に、未 push のコミットが docs/ai-logs/ 以外を含むか検査する。
# 含む場合は "ask" を返し、ユーザーの承認を求める(AGENTS.md の Git Workflow を参照)。
# jq が入っていないため、入力 JSON は文字列として扱う。

input=$(cat)

# git push 以外は何もしない
[[ "$input" =~ git[[:space:]]+push ]] || exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# 比較先: 上流ブランチ。無ければ origin/main
base=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || echo origin/main)

files=$(git diff --name-only "$base"..HEAD 2>/dev/null)

# 同じコマンドで commit もする場合 (例: git commit ... && git push)、実行前の HEAD には
# これから作るコミットが含まれない。未コミットの変更 (ステージ済み・未ステージ・未追跡) も対象にする。
if [[ "$input" =~ git[[:space:]]+commit ]]; then
  files+=$'\n'$(git status --porcelain --untracked-files=all 2>/dev/null | cut -c4- | sed 's/.* -> //')
fi

others=$(printf '%s\n' "$files" | sed '/^$/d' | grep -v '^docs/ai-logs/' | sort -u)
[ -z "$others" ] && exit 0

# JSON 文字列用にエスケープし、改行を ", " でつなぐ
list=$(printf '%s' "$others" | sed 's/\\/\\\\/g; s/"/\\"/g' | paste -sd, - | sed 's/,/, /g')

# push 先が main かを判定する。
# - 引数に refspec として main (main / HEAD:main / +main など) があれば main
# - refspec が無い (git push / git push origin) なら、現在のブランチが main のとき main
target=""
if [[ "$input" =~ git[[:space:]]+push([^\&\;\|\"]*) ]]; then
  read -r -a words <<< "${BASH_REMATCH[1]}"
  args=()
  for w in "${words[@]}"; do [[ "$w" == -* ]] || args+=("$w"); done
  if (( ${#args[@]} >= 2 )); then
    for r in "${args[@]:1}"; do
      [[ "${r##*:}" == main || "${r##*:}" == refs/heads/main ]] && target=main
    done
  elif [ "$(git branch --show-current 2>/dev/null)" = main ]; then
    target=main
  fi
fi

if [ "$target" = main ]; then
  reason="【push 先: main (直接 push)】未 push のコミット (または同じコマンドでコミットされうる未コミットの変更) に docs/ai-logs/ 以外の変更があります: $list"
else
  reason="未 push のコミット (または同じコマンドでコミットされうる未コミットの変更) に docs/ai-logs/ 以外の変更があります: $list"
fi

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$reason"
exit 0
