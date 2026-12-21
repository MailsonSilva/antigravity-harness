#!/usr/bin/env bash
# Sincroniza o submodule upstream/harness2 (google-research/harness2) e valida
# os perfis/superficies do antigravity-harness sem modificar o upstream.
# Uso:
#   ./scripts/sync-upstream.sh [--pinned] [--skip-validate]

set -euo pipefail

PINNED="false"
SKIP_VALIDATE="false"

for arg in "$@"; do
    case "$arg" in
        --pinned) PINNED="true" ;;
        --skip-validate) SKIP_VALIDATE="true" ;;
        *)
            echo "Uso: $0 [--pinned] [--skip-validate]" >&2
            exit 1
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
UPSTREAM_DIR="$REPO_ROOT/upstream/harness2"

if [ ! -f "$REPO_ROOT/.gitmodules" ]; then
    echo "Arquivo .gitmodules nao encontrado em $REPO_ROOT." >&2
    exit 1
fi

cd "$REPO_ROOT"

OLD_SHA=""
if [ -e "$UPSTREAM_DIR/.git" ]; then
    OLD_SHA="$(git -C "$UPSTREAM_DIR" rev-parse HEAD 2>/dev/null || true)"
fi

if [ "$PINNED" = "true" ]; then
    echo "Sincronizando upstream/harness2 no commit fixado..."
    git submodule update --init upstream/harness2
else
    echo "Atualizando upstream/harness2 para o topo do branch remoto..."
    git submodule update --init --remote upstream/harness2
fi

NEW_SHA="$(git -C "$UPSTREAM_DIR" rev-parse HEAD)"
echo "SHA anterior: ${OLD_SHA:-<nenhum>}"
echo "SHA atual:    $NEW_SHA"

if [ -n "$OLD_SHA" ] && [ "$OLD_SHA" != "$NEW_SHA" ]; then
    echo
    echo "Novos commits no upstream/harness2:"
    git -C "$UPSTREAM_DIR" log "${OLD_SHA}..${NEW_SHA}" --oneline
elif [ -n "$OLD_SHA" ]; then
    echo "upstream/harness2 ja esta atualizado."
fi

if [ "$SKIP_VALIDATE" = "false" ]; then
    echo
    echo "Validando perfis e superficies via bridge/harness2_bridge.py..."
    if command -v python3 >/dev/null 2>&1; then
        PY_CMD="python3"
    else
        PY_CMD="python"
    fi
    "$PY_CMD" "$REPO_ROOT/bridge/harness2_bridge.py" validate --profile all --surface both --jinja-safe
fi

echo
echo "Sincronizacao concluida com sucesso!"
