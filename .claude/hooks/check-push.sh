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

others=$(git diff --name-only "$base"..HEAD 2>/dev/null | grep -v '^docs/ai-logs/')
[ -z "$others" ] && exit 0

# JSON 文字列用にエスケープし、改行を ", " でつなぐ
list=$(printf '%s' "$others" | sed 's/\\/\\\\/g; s/"/\\"/g' | paste -sd, - | sed 's/,/, /g')

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"未 push のコミットに docs/ai-logs/ 以外の変更があります: %s"}}\n' "$list"
exit 0
