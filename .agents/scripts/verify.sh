#!/usr/bin/env bash
# ==============================================================================
# Antigravity Harness - Verificação Unificada de Qualidade (Linux / macOS / CI)
# Executa Design System Gate, dart format, análise estática e suíte de testes (-j 1)
# ==============================================================================

set -euo pipefail

SKIP_TESTS="false"
SKIP_LINT="false"
SKIP_FORMAT="false"
APP_PATH="."

while [ $# -gt 0 ]; do
    case "$1" in
        --skip-tests)
            SKIP_TESTS="true"
            shift
            ;;
        --skip-lint)
            SKIP_LINT="true"
            shift
            ;;
        --skip-format)
            SKIP_FORMAT="true"
            shift
            ;;
        --app-path)
            APP_PATH="${2:-.}"
            shift 2
            ;;
        -h|--help)
            echo "Uso: ./verify.sh [--skip-lint] [--skip-format] [--skip-tests] [--app-path dir]"
            exit 0
            ;;
        *)
            echo "Argumento desconhecido: $1" >&2
            exit 1
            ;;
    esac
done

echo "====================================================="
echo "  🔍 Verificação de Qualidade do Antigravity Harness "
echo "====================================================="

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INITIAL_DIR="$(pwd)"
TARGET_DIR="$APP_PATH"
if [ ! -f "$TARGET_DIR/pubspec.yaml" ] && [ -f "apps/mobile/pubspec.yaml" ]; then
    TARGET_DIR="apps/mobile"
fi
TARGET_DIR_ABS="$(cd "$TARGET_DIR" && pwd)"

HARNESS_YAML_PATH=""
for cand in "$TARGET_DIR_ABS/.agents/harness.yaml" "$INITIAL_DIR/.agents/harness.yaml" "$SCRIPT_DIR/../harness.yaml"; do
    if [ -f "$cand" ]; then
        HARNESS_YAML_PATH="$cand"
        break
    fi
done

extract_yaml_list() {
    local yaml_file="$1"
    local target_key="$2"
    [ -f "$yaml_file" ] || return 0
    awk -v key="$target_key" '
        function trim(s) {
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
            return s
        }
        function clean_item(s) {
            s = trim(s)
            gsub(/^["'\'']|["'\'']$/, "", s)
            gsub(/\\/, "/", s)
            sub(/^\.\//, "", s)
            sub(/\/+$/, "", s)
            return s
        }
        {
            sub(/\r$/, "")
            sub(/[[:space:]]+#.*$/, "")
            if (trim($0) == "") next

            if ($0 ~ "^[[:space:]]*" key ":[[:space:]]*") {
                val = $0
                sub("^[[:space:]]*" key ":[[:space:]]*", "", val)
                val = trim(val)
                in_list = 0
                if (val == "[]") {
                    next
                } else if (val ~ /^\[.*\]$/) {
                    gsub(/^\[|\]$/, "", val)
                    n = split(val, arr, ",")
                    for (i = 1; i <= n; i++) {
                        item = clean_item(arr[i])
                        if (item != "") print item
                    }
                    next
                } else if (val == "") {
                    in_list = 1
                    next
                }
            }
            if (in_list) {
                if ($0 ~ /^[[:space:]]+-[[:space:]]+/) {
                    item = $0
                    sub(/^[[:space:]]+-[[:space:]]+/, "", item)
                    item = clean_item(item)
                    if (item != "") print item
                } else if ($0 ~ /^[[:space:]]*[A-Za-z0-9_]+:/) {
                    in_list = 0
                }
            }
        }
    ' "$yaml_file"
}

DESIGN_SYSTEM_DIRS=()
DESIGN_SYSTEM_IGNORE=()

if [ -n "$HARNESS_YAML_PATH" ]; then
    while IFS= read -r line; do
        [ -n "$line" ] && DESIGN_SYSTEM_DIRS+=("$line")
    done < <(extract_yaml_list "$HARNESS_YAML_PATH" "design_system_dirs")

    while IFS= read -r line; do
        [ -n "$line" ] && DESIGN_SYSTEM_IGNORE+=("$line")
    done < <(extract_yaml_list "$HARNESS_YAML_PATH" "design_system_ignore")
fi

is_ignored_path() {
    local rel_path="$1"
    rel_path="${rel_path#./}"
    local entry
    for entry in "${DESIGN_SYSTEM_IGNORE[@]:-}"; do
        [ -z "$entry" ] && continue
        if [ "$rel_path" = "$entry" ] || [[ "$rel_path" == "$entry/"* ]]; then
            return 0
        fi
    done
    return 1
}

HAS_PUBSPEC="false"
HAS_PACKAGE_JSON="false"
[ -f "$TARGET_DIR_ABS/pubspec.yaml" ] && HAS_PUBSPEC="true"
[ -f "$TARGET_DIR_ABS/package.json" ] && HAS_PACKAGE_JSON="true"

pushd "$TARGET_DIR" >/dev/null
cleanup() {
    popd >/dev/null || true
}
trap cleanup EXIT

if [ "$HAS_PUBSPEC" = "false" ] && [ "$HAS_PACKAGE_JSON" = "true" ]; then
    IS_RN="false"
    if grep -qE '"(expo|react-native)"[[:space:]]*:' package.json; then
        IS_RN="true"
        STACK_LABEL="React Native / Expo"
    else
        STACK_LABEL="Web / Node.js"
    fi
    echo "📦 Stack detectada automaticamente: $STACK_LABEL ($TARGET_DIR)"

    HAS_LINT="false"
    HAS_TEST="false"
    HAS_BUILD="false"
    grep -qE '"lint"[[:space:]]*:' package.json && HAS_LINT="true"
    grep -qE '"test"[[:space:]]*:' package.json && HAS_TEST="true"
    grep -qE '"build"[[:space:]]*:' package.json && HAS_BUILD="true"

    if [ "$SKIP_LINT" = "false" ]; then
        if [ -f "tsconfig.json" ]; then
            echo ""
            echo "[1/3] Executando checagem TypeScript (npx tsc --noEmit)..."
            npx tsc --noEmit
            echo "✔ TypeScript sem erros."
        else
            echo ""
            echo "[1/3] tsconfig.json não encontrado (pulando tsc)."
        fi

        if [ "$HAS_LINT" = "true" ]; then
            echo ""
            echo "[2/3] Executando lint (npm run lint)..."
            npm run lint
            echo "✔ Lint aprovado."
        else
            echo ""
            echo "[2/3] Script 'lint' ausente em package.json (pulando lint)."
        fi
    else
        echo ""
        echo "[1/3] TypeScript ignorado (--skip-lint)."
        echo "[2/3] Lint ignorado (--skip-lint)."
    fi

    if [ "$SKIP_TESTS" = "false" ]; then
        if [ "$IS_RN" = "true" ]; then
            if [ "$HAS_TEST" = "true" ]; then
                echo ""
                echo "[3/3] Executando testes RN (npm test -- --ci --watchAll=false)..."
                npm test -- --ci --watchAll=false
                echo "✔ Testes RN aprovados."
            else
                echo ""
                echo "[3/3] Script 'test' ausente em package.json (pulando testes)."
            fi
        else
            if [ "$HAS_BUILD" = "true" ]; then
                echo ""
                echo "[3/3] Executando build de produção (npm run build)..."
                npm run build
                echo "✔ Build de produção aprovado."
            fi
            if [ "$HAS_TEST" = "true" ] && ! grep -q "no test specified" package.json; then
                echo ""
                echo "[3/3+] Executando testes (npm test)..."
                npm test
                echo "✔ Testes aprovados."
            fi
        fi
    else
        echo ""
        echo "[3/3] Testes/build ignorados (--skip-tests)."
    fi

    echo ""
    echo "====================================================="
    echo "  🎉 Gate de Qualidade ($STACK_LABEL) Aprovado!       "
    echo "====================================================="
    exit 0
fi

if [ "$SKIP_LINT" = "false" ]; then
    # 1. Design System Gate
    ACTIVE_UI_DIRS=()
    for d in "${DESIGN_SYSTEM_DIRS[@]:-}"; do
        [ -n "$d" ] && [ -d "$d" ] && ACTIVE_UI_DIRS+=("$d")
    done

    if [ "${#ACTIVE_UI_DIRS[@]}" -eq 0 ]; then
        for fallback in "lib/features" "lib/pages" "lib/components" "lib/widgets"; do
            [ -d "$fallback" ] && ACTIVE_UI_DIRS+=("$fallback")
        done
    fi

    if [ "${#ACTIVE_UI_DIRS[@]}" -gt 0 ]; then
        DIRS_DISPLAY="$(IFS=', '; echo "${ACTIVE_UI_DIRS[*]}")"
        echo ""
        echo "[1/4] Executando Design System Gate em $TARGET_DIR ($DIRS_DISPLAY)..."
        VIOLATIONS=""
        while IFS= read -r -d '' dart_file; do
            norm_file="${dart_file#./}"
            if is_ignored_path "$norm_file"; then
                continue
            fi
            file_hits="$(awk -v fname="$norm_file" '
                /^[[:space:]]*\/\// { next }
                {
                    orig = $0
                    sanitized = $0
                    gsub(/Colors\.transparent([^A-Za-z0-9_]|$)/, " ", sanitized)
                    if (sanitized ~ /Color\(0x/ || sanitized ~ /(^|[^A-Za-z0-9_])Colors\.[A-Za-z0-9_]+/) {
                        gsub(/^[[:space:]]+|[[:space:]]+$/, "", orig)
                        printf "%s:%d: %s\n", fname, NR, orig
                    }
                }
            ' "$dart_file")"
            if [ -n "$file_hits" ]; then
                if [ -n "$VIOLATIONS" ]; then
                    VIOLATIONS="${VIOLATIONS}"$'\n'"${file_hits}"
                else
                    VIOLATIONS="$file_hits"
                fi
            fi
        done < <(find "${ACTIVE_UI_DIRS[@]}" -type f -name "*.dart" -print0)

        if [ -n "$VIOLATIONS" ]; then
            echo "❌ Violação de Design System ($DIRS_DISPLAY):"
            while IFS= read -r vline; do
                echo "   $vline"
            done <<< "$VIOLATIONS"
            echo "Substitua cores hardcoded (Color(0x...) / Colors.*) pelos tokens semânticos de lib/core/theme/ (_references/brand/DESIGN_SYSTEM.md) ou adicione em design_system_ignore."
            exit 1
        fi
        echo "✔ Design System Gate aprovado (zero cores hardcoded em $DIRS_DISPLAY)."
    else
        echo ""
        echo "[1/4] Nenhum diretório UI (lib/features, lib/pages, lib/components, lib/widgets) encontrado em $TARGET_DIR (pulando Design System Gate)."
    fi

    # 2. Formatação (dart format)
    if [ "$SKIP_FORMAT" = "false" ]; then
        echo ""
        echo "[2/4] Verificando formatação em $TARGET_DIR (dart format)..."
        if ! dart format --output=none --set-exit-if-changed .; then
            echo "❌ Falha na formatação Dart. Execute 'dart format .' ou use --skip-format." >&2
            exit 1
        fi
        echo "✔ Formatação Dart alinhada."
    else
        echo ""
        echo "[2/4] Formatação Dart ignorada (--skip-format)."
    fi

    # 3. Análise Estática (Dart Analyzer)
    echo ""
    echo "[3/4] Executando análise estática em $TARGET_DIR (dart analyze)..."
    dart analyze
    echo "✔ Análise estática limpa sem avisos."
else
    echo ""
    echo "[1/4] Design System Gate ignorado (--skip-lint)."
    echo "[2/4] Formatação Dart ignorada (--skip-lint)."
    echo "[3/4] Análise estática ignorada (--skip-lint)."
fi

# 4. Bateria de Testes com concorrência segura (-j 1 para isolamento SQLite)
if [ "$SKIP_TESTS" = "false" ]; then
    if [ -d "test" ]; then
        echo ""
        echo "[4/4] Executando suíte de testes em $TARGET_DIR (flutter test -j 1)..."
        flutter test -j 1
        echo "✔ Todos os testes passaram com sucesso!"
    else
        echo ""
        echo "[4/4] Diretório de testes 'test/' não encontrado em $TARGET_DIR (pulando testes)."
    fi
else
    echo ""
    echo "[4/4] Testes ignorados (--skip-tests)."
fi

echo ""
echo "====================================================="
echo "  🎉 Gate de Qualidade Aprovado com Sucesso!         "
echo "====================================================="
