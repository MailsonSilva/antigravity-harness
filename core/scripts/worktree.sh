#!/usr/bin/env bash
# ==============================================================================
# Antigravity Harness - Gerenciador de Git Worktrees por Card (Linux/macOS/WSL)
# Isolamento da Esteira AI Squad: 1 card = 1 branch = 1 worktree
# Uso:
#   ./.agents/scripts/worktree.sh create <card-id> [base-ref]
#   ./.agents/scripts/worktree.sh status <card-id>
#   ./.agents/scripts/worktree.sh remove <card-id> [--force]
# ==============================================================================

set -euo pipefail

COMMAND="${1:-}"
CARD_ID="${2:-}"
EXTRA_ARG="${3:-}"

if [ -z "$COMMAND" ] || [ -z "$CARD_ID" ]; then
    echo "Uso: ./worktree.sh <create|status|remove> <card-id> [base-ref|--force]" >&2
    exit 1
fi

if ! printf '%s' "$CARD_ID" | grep -qE '^[A-Za-z0-9._-]+$'; then
    echo "Erro: CardId inválido '$CARD_ID'. Use apenas letras, números, '.', '_' ou '-'." >&2
    exit 1
fi

REPO_ROOT="$(git rev-parse --show-toplevel)"
WORKTREE_ROOT_REL=".worktrees"

if [ -f "$REPO_ROOT/.agents/runtime.json" ]; then
    parsed_root="$(sed -n 's/.*"worktree_root"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$REPO_ROOT/.agents/runtime.json" | head -n1 || true)"
    [ -n "$parsed_root" ] && WORKTREE_ROOT_REL="$parsed_root"
fi

WORKTREE_ROOT_ABS="$REPO_ROOT/$WORKTREE_ROOT_REL"
WORKTREE_PATH="$WORKTREE_ROOT_ABS/$CARD_ID"
BRANCH_NAME="squad/$CARD_ID"

case "$COMMAND" in
    create)
        BASE_REF="${EXTRA_ARG:-HEAD}"
        mkdir -p "$WORKTREE_ROOT_ABS"
        if [ -d "$WORKTREE_PATH" ]; then
            SHA="$(git -C "$WORKTREE_PATH" rev-parse HEAD)"
            echo "worktree_exists=true"
            echo "card_id=$CARD_ID"
            echo "branch=$BRANCH_NAME"
            echo "worktree=$WORKTREE_ROOT_REL/$CARD_ID"
            echo "commit_sha=$SHA"
            exit 0
        fi
        if git show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
            git worktree add "$WORKTREE_PATH" "$BRANCH_NAME"
        else
            git worktree add -b "$BRANCH_NAME" "$WORKTREE_PATH" "$BASE_REF"
        fi
        SHA="$(git -C "$WORKTREE_PATH" rev-parse HEAD)"
        echo "card_id=$CARD_ID"
        echo "branch=$BRANCH_NAME"
        echo "worktree=$WORKTREE_ROOT_REL/$CARD_ID"
        echo "commit_sha=$SHA"
        ;;
    status)
        if [ ! -d "$WORKTREE_PATH" ]; then
            echo "Erro: Worktree não encontrada para o card '$CARD_ID': $WORKTREE_PATH" >&2
            exit 1
        fi
        CURRENT_BRANCH="$(git -C "$WORKTREE_PATH" rev-parse --abbrev-ref HEAD)"
        SHA="$(git -C "$WORKTREE_PATH" rev-parse HEAD)"
        DIRTY_OUT="$(git -C "$WORKTREE_PATH" status --short)"
        DIRTY="false"
        [ -n "$DIRTY_OUT" ] && DIRTY="true"
        echo "card_id=$CARD_ID"
        echo "branch=$CURRENT_BRANCH"
        echo "worktree=$WORKTREE_ROOT_REL/$CARD_ID"
        echo "commit_sha=$SHA"
        echo "dirty=$DIRTY"
        if [ "$DIRTY" = "true" ]; then
            printf '%s\n' "$DIRTY_OUT" | sed 's/^/change=/'
        fi
        ;;
    remove)
        if [ -d "$WORKTREE_PATH" ]; then
            if [ "$EXTRA_ARG" = "--force" ]; then
                git worktree remove --force "$WORKTREE_PATH"
            else
                git worktree remove "$WORKTREE_PATH"
            fi
        fi
        git worktree prune
        echo "removed=true"
        echo "card_id=$CARD_ID"
        echo "worktree=$WORKTREE_ROOT_REL/$CARD_ID"
        ;;
    *)
        echo "Subcomando desconhecido: $COMMAND (use create, status ou remove)" >&2
        exit 1
        ;;
esac
