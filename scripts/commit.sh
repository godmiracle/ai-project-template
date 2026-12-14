#!/usr/bin/env bash

set -Eeuo pipefail

if [[ $# -lt 2 ]]; then
  echo "用法：$0 \"commit message\" <path> [<path> ...]" >&2
  echo "只会暂存命令行明确指定的路径。" >&2
  exit 2
fi

commit_message="$1"
shift

if [[ -z "$commit_message" ]]; then
  echo "commit message 不能为空。" >&2
  exit 2
fi

git add -- "$@"

if git diff --cached --quiet --exit-code; then
  echo "指定路径没有可提交的变更。" >&2
  exit 1
fi

git diff --cached --check
git diff --cached --stat
git commit -m "$commit_message"
