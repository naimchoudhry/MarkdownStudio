#!/bin/bash
# Usage: mk-audit.sh <name> <sparse pattern>...  — sparse auditor worktree off clear-rewrite (no src)
set -e
name=$1; shift
cd "$(git rev-parse --show-toplevel)"
git worktree add -q --no-checkout -b "clear-rewrite-$name" "../MarkdownStudio-worktrees/$name" clear-rewrite
cd "../MarkdownStudio-worktrees/$name"
git config extensions.worktreeConfig true
git sparse-checkout init --no-cone
printf '%s\n' /clear/roles/auditor-evidence.md /units/Package.swift '/units/*/contract/' "$@" | git sparse-checkout set --no-cone --stdin
git read-tree -mu HEAD
echo "made $name: $(find units -path '*/src/*' | wc -l | tr -d ' ') src files, $(find units -path '*/tests/audit/*' -name '*.swift' | wc -l | tr -d ' ') audit files"
