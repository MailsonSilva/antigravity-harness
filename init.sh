#!/usr/bin/env bash
# ==============================================================================
# Antigravity Harness Setup & Update (Linux / macOS / WSL)
# Configura ou atualiza o ambiente Antigravity (v5 Modular) no projeto-alvo.
# Uso:
#   ./init.sh                              # modo interativo: pergunta qual stack usar
#   ./init.sh flutter      [caminho_destino] [--entry-file AGENTS.md] [--with-optional-mcps] [--init-app] [--app-dir apps/mobile]
#   ./init.sh react-native [caminho_destino] [--entry-file AGENTS.md] [--with-optional-mcps]
#   ./init.sh web          [caminho_destino] [--entry-file AGENTS.md] [--repo owner/repo] [--branch main]
# ==============================================================================

set -euo pipefail

HARNESS_VERSION="5.0.0"
PROFILE=""
TARGET_DIR="$(pwd)"
REPO="MailsonSilva/antigravity-harness"
BRANCH="main"
APP_DIR=""
ORG="com.example"
PROJECT_NAME=""
ENTRY_FILE="AGENTS.md"
INIT_APP="false"
WITH_OPTIONAL_MCPS="false"

while [ $# -gt 0 ]; do
    case "$1" in
        --with-optional-mcps)
            WITH_OPTIONAL_MCPS="true"
            shift
            ;;
        --init-app)
            INIT_APP="true"
            shift
            ;;
        --org)
            ORG="${2:-com.example}"
            shift 2
            ;;
        --project-name)
            PROJECT_NAME="${2:-}"
            shift 2
            ;;
        --repo)
            REPO="${2:-}"
            shift 2
            ;;
        --branch)
            BRANCH="${2:-main}"
            shift 2
            ;;
        --app-dir)
            APP_DIR="${2:-}"
            shift 2
            ;;
        --entry-file)
            ENTRY_FILE="${2:-AGENTS.md}"
            shift 2
            ;;
        -h|--help)
            echo "Uso: ./init.sh <perfil> [caminho_destino] [--entry-file AGENTS.md] [--with-optional-mcps] [--init-app] [--org com.example] [--project-name app] [--app-dir dir] [--repo owner/repo] [--branch main]"
            exit 0
            ;;
        *)
            if [ -z "$PROFILE" ]; then
                PROFILE="$1"
            else
                TARGET_DIR="$1"
            fi
            shift
            ;;
    esac
done

# (removido check obrigatorio de PROFILE acima para suportar selecao interativa)

TEMP_CLONE_DIR=""
cleanup() {
    if [ -n "$TEMP_CLONE_DIR" ] && [ -d "$TEMP_CLONE_DIR" ]; then
        rm -rf "$TEMP_CLONE_DIR"
    fi
}
trap cleanup EXIT

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_TYPE="local"
HARNESS_ROOT="$SCRIPT_DIR"

if [ ! -d "$HARNESS_ROOT/core" ]; then
    SOURCE_TYPE="remote"
    TEMP_CLONE_DIR="$(mktemp -d)"
    echo "🌐 Baixando Antigravity Harness ($REPO@$BRANCH)..."
    git clone --quiet --depth 1 --branch "$BRANCH" "https://github.com/$REPO.git" "$TEMP_CLONE_DIR"
    HARNESS_ROOT="$TEMP_CLONE_DIR"
fi

CORE_DIR="$HARNESS_ROOT/core"
PROFILES_ROOT="$HARNESS_ROOT/profiles"

if [ ! -d "$CORE_DIR" ] || [ ! -d "$PROFILES_ROOT" ]; then
    echo "Erro: Estrutura inválida em $HARNESS_ROOT."
    exit 1
fi

# Resolver lista de perfis e permitir seleção interativa quando $PROFILE vier vazio
AVAILABLE_PROFILES=()
for yaml_file in "$PROFILES_ROOT"/*/profile.yaml; do
    [ -f "$yaml_file" ] || continue
    p_name="$(awk -F': *' '/^name:/{gsub(/["'\'' ]/, "", $2); print $2; exit}' "$yaml_file")"
    [ -n "$p_name" ] && AVAILABLE_PROFILES+=("$p_name")
done

if [ -z "$PROFILE" ]; then
    if [ ! -t 0 ]; then
        echo "Uso: ./init.sh <${AVAILABLE_PROFILES[*]}> [caminho_destino] [--with-optional-mcps]" >&2
        exit 1
    fi
    echo ""
    echo "Selecione o perfil para este projeto:"
    idx=1
    for yaml_file in "$PROFILES_ROOT"/*/profile.yaml; do
        [ -f "$yaml_file" ] || continue
        p_name="$(awk -F': *' '/^name:/{gsub(/["'\'' ]/, "", $2); print $2; exit}' "$yaml_file")"
        p_disp="$(awk -F': *' '/^display_name:/{sub(/^display_name: */, ""); gsub(/^["'\'']|["'\'']$/, ""); print; exit}' "$yaml_file")"
        echo "  [$idx] $p_name — $p_disp"
        idx=$((idx + 1))
    done
    printf "Opcao (numero ou nome): "
    read -r choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#AVAILABLE_PROFILES[@]}" ]; then
        PROFILE="${AVAILABLE_PROFILES[$((choice - 1))]}"
    else
        PROFILE="$choice"
    fi
    if [ "$WITH_OPTIONAL_MCPS" = "false" ]; then
        printf "Habilitar MCPs opcionais? [s/N]: "
        read -r mcp_ans
        case "$mcp_ans" in
            s|S|sim|SIM|y|Y|yes|YES) WITH_OPTIONAL_MCPS="true" ;;
        esac
    fi
    if [ "$PROFILE" = "flutter" ] && [ "$INIT_APP" = "false" ] && [ ! -f "$TARGET_DIR/pubspec.yaml" ]; then
        printf "Executar scaffolding inicial Flutter (--init-app)? [s/N]: "
        read -r init_ans
        case "$init_ans" in
            s|S|sim|SIM|y|Y|yes|YES) INIT_APP="true" ;;
        esac
    fi
fi

# Resolver perfil dinamicamente via profile.yaml
SELECTED_PROFILE_DIR=""
PROFILE_NAME=""
PROFILE_MD=""
SELECTED_YAML=""

for yaml_file in "$PROFILES_ROOT"/*/profile.yaml; do
    [ -f "$yaml_file" ] || continue
    p_name="$(awk -F': *' '/^name:/{gsub(/["'\'' ]/, "", $2); print $2; exit}' "$yaml_file")"
    p_rules="$(awk -F': *' '/^rules_file:/{gsub(/["'\'' ]/, "", $2); print $2; exit}' "$yaml_file")"
    [ -z "$p_rules" ] && p_rules="$(awk -F': *' '/^gemini_file:/{gsub(/["'\'' ]/, "", $2); print $2; exit}' "$yaml_file")"
    p_aliases="$(awk '/^aliases:/{flag=1; next} /^[a-zA-Z0-9_]+:/{flag=0} flag && /^ *- /{gsub(/^ *- *|["'\'' ]/, ""); print}' "$yaml_file")"

    if [ "$p_name" = "$PROFILE" ] || echo "$p_aliases" | grep -qx "$PROFILE"; then
        SELECTED_PROFILE_DIR="$(dirname "$yaml_file")"
        PROFILE_NAME="$p_name"
        PROFILE_MD="$p_rules"
        SELECTED_YAML="$yaml_file"
        break
    fi
done

if [ -z "$SELECTED_PROFILE_DIR" ]; then
    echo "Erro: Perfil '$PROFILE' não encontrado em $PROFILES_ROOT."
    exit 1
fi

mkdir -p "$TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"

echo "🚀 Configurando Antigravity Harness ($PROFILE_NAME)..."
echo "📁 Destino: $TARGET_DIR"

AGENTS_DIR="$TARGET_DIR/.agents"
WORKFLOWS_DIR="$AGENTS_DIR/workflows"
SKILLS_DIR="$AGENTS_DIR/skills"
SPECS_DIR="$TARGET_DIR/_specs"
MANIFEST_PATH="$AGENTS_DIR/.harness-manifest.json"

NOW_UTC="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
INSTALLED_AT="$NOW_UTC"
PREV_SKILLS=""
if [ -f "$MANIFEST_PATH" ]; then
    prev_inst="$(sed -n 's/.*"installedAt"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$MANIFEST_PATH" | head -n1 || true)"
    [ -n "$prev_inst" ] && INSTALLED_AT="$prev_inst"
    PREV_SKILLS="$(awk '/"managedSkills"/{flag=1} flag{print} /\]/{if(flag) exit}' "$MANIFEST_PATH" | grep -oE '"[^"]+"' | grep -v '"managedSkills"' | tr -d '"' || true)"
fi

# Backup de arquivos gerenciados existentes
[ -z "$ENTRY_FILE" ] && ENTRY_FILE="AGENTS.md"
TARGET_ENTRY_FILE="$TARGET_DIR/$ENTRY_FILE"
if [ -f "$TARGET_ENTRY_FILE" ] || [ -f "$TARGET_DIR/GEMINI.md" ] || [ -d "$WORKFLOWS_DIR" ] || [ -d "$AGENTS_DIR/sub_agents" ] || [ -f "$AGENTS_DIR/mcp.json" ] || [ -f "$AGENTS_DIR/mcp_config.json" ] || [ -f "$AGENTS_DIR/harness.yaml" ] || [ -d "$AGENTS_DIR/rules" ]; then
    BACKUP_DIR="/tmp/harness-backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$BACKUP_DIR/.agents"
    if [ -f "$TARGET_ENTRY_FILE" ]; then
        mkdir -p "$(dirname "$BACKUP_DIR/$ENTRY_FILE")"
        cp "$TARGET_ENTRY_FILE" "$BACKUP_DIR/$ENTRY_FILE"
    fi
    if [ "$ENTRY_FILE" != "GEMINI.md" ] && [ -f "$TARGET_DIR/GEMINI.md" ]; then
        cp "$TARGET_DIR/GEMINI.md" "$BACKUP_DIR/GEMINI.md"
    fi
    [ -d "$WORKFLOWS_DIR" ] && cp -R "$WORKFLOWS_DIR" "$BACKUP_DIR/.agents/workflows"
    [ -d "$AGENTS_DIR/sub_agents" ] && cp -R "$AGENTS_DIR/sub_agents" "$BACKUP_DIR/.agents/sub_agents"
    [ -f "$AGENTS_DIR/mcp.json" ] && cp "$AGENTS_DIR/mcp.json" "$BACKUP_DIR/.agents/mcp.json"
    [ -f "$AGENTS_DIR/mcp_config.json" ] && cp "$AGENTS_DIR/mcp_config.json" "$BACKUP_DIR/.agents/mcp_config.json"
    [ -f "$AGENTS_DIR/harness.yaml" ] && cp "$AGENTS_DIR/harness.yaml" "$BACKUP_DIR/.agents/harness.yaml"
    [ -d "$AGENTS_DIR/rules" ] && cp -R "$AGENTS_DIR/rules" "$BACKUP_DIR/.agents/rules"
    [ -f "$TARGET_DIR/harness-studio.html" ] && cp "$TARGET_DIR/harness-studio.html" "$BACKUP_DIR/harness-studio.html"
    echo "🛟 Backup criado em: $BACKUP_DIR"
fi

# Limpar sobras legadas v3 conhecidas antes de instalar v4
rm -f \
    "$AGENTS_DIR/rules/global.md" \
    "$AGENTS_DIR/rules/mobile.md" \
    "$AGENTS_DIR/rules/web.md" \
    "$AGENTS_DIR/workflows/dev-cycle.yaml"
if [ -d "$AGENTS_DIR/rules" ] && [ -z "$(ls -A "$AGENTS_DIR/rules")" ]; then
    rmdir "$AGENTS_DIR/rules"
fi

mkdir -p "$AGENTS_DIR" "$WORKFLOWS_DIR" "$SKILLS_DIR" "$SPECS_DIR"

echo "📦 Atualizando workflows (plan.md e orchestrate.md)..."
cp -R "$CORE_DIR/workflows/"* "$WORKFLOWS_DIR/"

if [ -d "$CORE_DIR/sub_agents" ]; then
    echo "🤖 Atualizando subagentes canônicos (core/sub_agents)..."
    rm -rf "$AGENTS_DIR/sub_agents"
    mkdir -p "$AGENTS_DIR/sub_agents"
    cp -R "$CORE_DIR/sub_agents/"* "$AGENTS_DIR/sub_agents/"
fi

echo "🧠 Instalando skills core e biblioteca sob demanda ($PROFILE_NAME)..."
SKILLS_LIBRARY_DIR="$AGENTS_DIR/skills_library"
mkdir -p "$SKILLS_LIBRARY_DIR"
MANAGED_SKILLS=()
SKILLS_LIBRARY=()
if [ -d "$CORE_DIR/skills" ]; then
    for s in "$CORE_DIR/skills"/*; do
        [ -d "$s" ] || continue
        sname="$(basename "$s")"
        rm -rf "$SKILLS_DIR/$sname"
        cp -R "$s" "$SKILLS_DIR/$sname"
        MANAGED_SKILLS+=("$sname")
    done
fi
if [ -d "$SELECTED_PROFILE_DIR/skills" ]; then
    for s in "$SELECTED_PROFILE_DIR/skills"/*; do
        [ -d "$s" ] || continue
        sname="$(basename "$s")"
        rm -rf "$SKILLS_LIBRARY_DIR/$sname"
        cp -R "$s" "$SKILLS_LIBRARY_DIR/$sname"
        SKILLS_LIBRARY+=("$sname")
    done
fi

# Remover skills antigas do manifesto que saíram do conjunto core
if [ -n "$PREV_SKILLS" ]; then
    for old_s in $PREV_SKILLS; do
        keep="false"
        for cur_s in "${MANAGED_SKILLS[@]}"; do
            if [ "$old_s" = "$cur_s" ]; then
                keep="true"
                break
            fi
        done
        if [ "$keep" = "false" ] && [ -d "$SKILLS_DIR/$old_s" ]; then
            rm -rf "$SKILLS_DIR/$old_s"
        fi
    done
fi

echo "📝 Gerando $ENTRY_FILE na raiz do projeto..."
mkdir -p "$(dirname "$TARGET_ENTRY_FILE")"
cat "$CORE_DIR/AGENTS.base.md" > "$TARGET_ENTRY_FILE"
printf "\n---\n\n" >> "$TARGET_ENTRY_FILE"
cat "$SELECTED_PROFILE_DIR/$PROFILE_MD" >> "$TARGET_ENTRY_FILE"

RESOLVED_APP_DIR="."
if [ "$PROFILE_NAME" = "flutter" ]; then
    RESOLVED_APP_DIR="$APP_DIR"
    if [ -z "$RESOLVED_APP_DIR" ]; then
        if [ -f "$TARGET_DIR/apps/mobile/pubspec.yaml" ]; then
            RESOLVED_APP_DIR="apps/mobile"
        else
            RESOLVED_APP_DIR="."
        fi
    fi
    printf "\n---\n\n## Workspace Flutter Detectado\n- Diretório do pacote Dart/Flutter: \`%s\` (execute \`flutter test\` e \`dart analyze\` a partir deste caminho).\n" "$RESOLVED_APP_DIR" >> "$TARGET_ENTRY_FILE"
fi
if [ "$ENTRY_FILE" != "GEMINI.md" ] && [ -f "$TARGET_DIR/GEMINI.md" ]; then
    echo "⚠️ Detectado 'GEMINI.md' legado na raiz (preservado). As diretrizes v5 foram geradas em '$ENTRY_FILE'; revise ou remova o arquivo antigo se não for mais usado."
fi

# Copiar harness-studio.html, COMANDOS.md e inicializar templates se ausentes
if [ -f "$HARNESS_ROOT/harness-studio.html" ]; then
    cp "$HARNESS_ROOT/harness-studio.html" "$TARGET_DIR/harness-studio.html"
fi
if [ -f "$HARNESS_ROOT/COMANDOS.md" ]; then
    cp "$HARNESS_ROOT/COMANDOS.md" "$AGENTS_DIR/COMANDOS.md"
fi
if [ -d "$CORE_DIR/scripts" ]; then
    mkdir -p "$AGENTS_DIR/scripts"
    for script_name in verify.ps1 verify.sh worktree.ps1 worktree.sh; do
        if [ -f "$CORE_DIR/scripts/$script_name" ]; then
            cp "$CORE_DIR/scripts/$script_name" "$AGENTS_DIR/scripts/$script_name"
        fi
    done
    [ -f "$AGENTS_DIR/scripts/verify.sh" ] && chmod +x "$AGENTS_DIR/scripts/verify.sh"
    [ -f "$AGENTS_DIR/scripts/worktree.sh" ] && chmod +x "$AGENTS_DIR/scripts/worktree.sh"
fi
if [ -f "$CORE_DIR/templates/runtime.json" ] && [ ! -f "$AGENTS_DIR/runtime.json" ]; then
    cp "$CORE_DIR/templates/runtime.json" "$AGENTS_DIR/runtime.json"
fi
# Garantir .worktrees/ no .gitignore (exceção pontual da Esteira AI Squad, sem alterar outras regras)
TARGET_GITIGNORE="$TARGET_DIR/.gitignore"
if [ -f "$TARGET_GITIGNORE" ]; then
    if ! grep -qE '^\.worktrees/?\r?$' "$TARGET_GITIGNORE"; then
        if [ -s "$TARGET_GITIGNORE" ] && [ "$(tail -c 1 "$TARGET_GITIGNORE" | wc -l)" -eq 0 ]; then
            printf '\n' >> "$TARGET_GITIGNORE"
        fi
        printf '# Esteira AI Squad (Git Worktrees)\n.worktrees/\n' >> "$TARGET_GITIGNORE"
    fi
else
    printf '# Esteira AI Squad (Git Worktrees)\n.worktrees/\n' > "$TARGET_GITIGNORE"
fi
if [ -f "$CORE_DIR/templates/board.json" ] && [ ! -f "$SPECS_DIR/board.json" ]; then
    cp "$CORE_DIR/templates/board.json" "$SPECS_DIR/board.json"
fi
if [ -f "$CORE_DIR/templates/prd-template.md" ] && [ ! -f "$SPECS_DIR/PRD.template.md" ]; then
    cp "$CORE_DIR/templates/prd-template.md" "$SPECS_DIR/PRD.template.md"
fi
if [ -f "$SPECS_DIR/task-board.md" ]; then
    echo "⚠️ Detectado '_specs/task-board.md' legado (preservado). A governança v5 usa '_specs/board.json'; recomenda-se arquivar o arquivo antigo para evitar ambiguidade."
fi
if [ -f "$CORE_DIR/templates/PROJECT_BRAIN.md" ] && [ ! -f "$AGENTS_DIR/PROJECT_BRAIN.md" ]; then
    cp "$CORE_DIR/templates/PROJECT_BRAIN.md" "$AGENTS_DIR/PROJECT_BRAIN.md"
fi
if [ -f "$CORE_DIR/templates/assistant.md" ] && [ ! -f "$AGENTS_DIR/assistant.md" ]; then
    cp "$CORE_DIR/templates/assistant.md" "$AGENTS_DIR/assistant.md"
fi
if [ -f "$CORE_DIR/templates/HARNESS_FEEDBACK.md" ] && [ ! -f "$AGENTS_DIR/HARNESS_FEEDBACK.md" ]; then
    cp "$CORE_DIR/templates/HARNESS_FEEDBACK.md" "$AGENTS_DIR/HARNESS_FEEDBACK.md"
fi
mkdir -p "$AGENTS_DIR/experience"
if [ -f "$CORE_DIR/templates/EXPERIENCE.md" ] && [ ! -f "$AGENTS_DIR/experience/EXPERIENCE.template.md" ]; then
    cp "$CORE_DIR/templates/EXPERIENCE.md" "$AGENTS_DIR/experience/EXPERIENCE.template.md"
fi
mkdir -p "$TARGET_DIR/_references/brand" "$TARGET_DIR/_references/screens"
if [ -f "$CORE_DIR/templates/DESIGN_SYSTEM.md" ] && [ ! -f "$TARGET_DIR/_references/brand/DESIGN_SYSTEM.md" ]; then
    cp "$CORE_DIR/templates/DESIGN_SYSTEM.md" "$TARGET_DIR/_references/brand/DESIGN_SYSTEM.md"
fi

# Scaffolding inicial do app Flutter (--init-app)
if [ "$INIT_APP" = "true" ] && [ "$PROFILE_NAME" = "flutter" ]; then
    TARGET_APP_PATH="$TARGET_DIR"
    [ -n "$APP_DIR" ] && TARGET_APP_PATH="$TARGET_DIR/$APP_DIR"
    mkdir -p "$TARGET_APP_PATH"

    if [ ! -f "$TARGET_APP_PATH/pubspec.yaml" ]; then
        RAW_NAME="${PROJECT_NAME:-$(basename "$TARGET_APP_PATH")}"
        RESOLVED_PROJECT_NAME="$(printf '%s' "$RAW_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/_/g; s/^_\+//; s/_\+$//')"
        if [ -z "$RESOLVED_PROJECT_NAME" ] || printf '%s' "$RESOLVED_PROJECT_NAME" | grep -qE '^[0-9]'; then
            RESOLVED_PROJECT_NAME="flutter_app"
        fi
        if command -v flutter >/dev/null 2>&1; then
            echo "📱 Executando flutter create ($RESOLVED_PROJECT_NAME)..."
            flutter create --org "$ORG" --project-name "$RESOLVED_PROJECT_NAME" "$TARGET_APP_PATH" || echo "⚠️ flutter create falhou; seguindo com criação de pastas."
        else
            echo "⚠️ Comando 'flutter' não encontrado no PATH; criando apenas estrutura de pastas."
        fi
    fi

    mkdir -p \
        "$TARGET_APP_PATH/lib/core/database" \
        "$TARGET_APP_PATH/lib/core/errors" \
        "$TARGET_APP_PATH/lib/core/network" \
        "$TARGET_APP_PATH/lib/core/theme" \
        "$TARGET_APP_PATH/lib/features" \
        "$TARGET_APP_PATH/test/core" \
        "$TARGET_APP_PATH/test/features" \
        "$TARGET_APP_PATH/integration_test" \
        "$TARGET_DIR/_references/brand" \
        "$TARGET_DIR/_references/screens"
fi

# Gerar .agents/mcp.json com base em mcps.default + mcps.optional (se --with-optional-mcps)
MCPS_DEFAULT="$(awk '/^mcps:/{m=1; next} m && /^[a-zA-Z0-9_]+:/{m=0} m && /^  default:/{d=1; next} m && /^  [a-zA-Z0-9_]+:/{d=0} m && d && /^    - /{gsub(/^    - *|["'\'' ]/, ""); print}' "$SELECTED_YAML")"
MCPS_OPTIONAL="$(awk '/^mcps:/{m=1; next} m && /^[a-zA-Z0-9_]+:/{m=0} m && /^  optional:/{o=1; next} m && /^  [a-zA-Z0-9_]+:/{o=0} m && o && /^    - /{gsub(/^    - *|["'\'' ]/, ""); print}' "$SELECTED_YAML")"

MCP_KEYS="$MCPS_DEFAULT"
if [ "$WITH_OPTIONAL_MCPS" = "true" ]; then
    MCP_KEYS="$(printf "%s\n%s" "$MCPS_DEFAULT" "$MCPS_OPTIONAL")"
fi

mcp_entry() {
    case "$1" in
        dart_mcp)
            printf '    "dart_mcp": {\n      "command": "dart",\n      "args": ["mcp-server"],\n      "description": "Inspeção da árvore de widgets, símbolos e testes Flutter."\n    }' ;;
        supabase_mcp)
            printf '    "supabase_mcp": {\n      "command": "npx",\n      "args": ["-y", "@supabase/mcp-server-supabase@latest"],\n      "description": "Inspeção de schema Postgres, migrations, RLS e Edge Functions."\n    }' ;;
        google_stitch)
            printf '    "google_stitch": {\n      "command": "npx",\n      "args": ["-y", "@google/stitch-mcp-server"],\n      "env": {"STITCH_REFERENCES_DIR": "./_references/screens", "STITCH_OUTPUT_DIR": "./_specs"},\n      "description": "Extração de Design Tokens a partir de telas em _references/screens/."\n    }' ;;
        patrol_mcp)
            printf '    "patrol_mcp": {\n      "command": "dart",\n      "args": ["run", "patrol_mcp"],\n      "description": "Testes E2E em dispositivos/emuladores com interação nativa via Patrol MCP."\n    }' ;;
        graft_ast)
            printf '    "graft_ast": {\n      "command": "graft",\n      "args": ["mcp", "--watch"],\n      "description": "Navegação em árvore sintática (AST) para localizar chamadas e impactos."\n    }' ;;
        ai_memory)
            printf '    "ai_memory": {\n      "command": "ai-memory",\n      "args": ["mcp"],\n      "env": {"AI_MEMORY_DB_PATH": "./.agents/memory/context.db"},\n      "description": "Memória episódica de decisões arquiteturais entre subagentes."\n    }' ;;
    esac
}

{
    printf '{\n  "mcpServers": {\n'
    first_mcp="true"
    SELECTED_MCP_KEYS=()
    for key in $MCP_KEYS; do
        [ -z "$key" ] && continue
        already="false"
        for existing in "${SELECTED_MCP_KEYS[@]:-}"; do
            if [ "$existing" = "$key" ]; then
                already="true"
                break
            fi
        done
        [ "$already" = "true" ] && continue
        entry="$(mcp_entry "$key" || true)"
        [ -z "$entry" ] && continue
        SELECTED_MCP_KEYS+=("$key")
        if [ "$first_mcp" = "false" ]; then
            printf ',\n'
        fi
        printf '%s' "$entry"
        first_mcp="false"
    done
    printf '\n  }\n}\n'
} > "$AGENTS_DIR/mcp.json"
cp "$AGENTS_DIR/mcp.json" "$AGENTS_DIR/mcp_config.json"

# Reconstruir SELECTED_MCP_KEYS no shell pai (subshell de redirecionamento nao propaga array)
SELECTED_MCP_KEYS=()
for key in $MCP_KEYS; do
    [ -z "$key" ] && continue
    already="false"
    for existing in "${SELECTED_MCP_KEYS[@]:-}"; do
        if [ "$existing" = "$key" ]; then
            already="true"
            break
        fi
    done
    [ "$already" = "true" ] && continue
    entry="$(mcp_entry "$key" || true)"
    [ -z "$entry" ] && continue
    SELECTED_MCP_KEYS+=("$key")
done

# Gerar/sincronizar .agents/harness.yaml (preservando workflow e workspaces customizados)
HARNESS_YAML_PATH="$AGENTS_DIR/harness.yaml"
WORKFLOW_BLOCK=""
if [ -f "$HARNESS_YAML_PATH" ] && grep -q '^workflow:' "$HARNESS_YAML_PATH"; then
    WORKFLOW_BLOCK="$(awk '
        { sub(/\r$/, "") }
        /^workflow:[[:space:]]*$/ { cap=1; print; next }
        cap && /^[a-zA-Z0-9_]+:/ { exit }
        cap { print }
    ' "$HARNESS_YAML_PATH" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')"
fi

if [ -z "$WORKFLOW_BLOCK" ]; then
    WORKFLOW_BLOCK='workflow:
  stop_gate: "always"        # always | medium_and_large | off
  require_plan: true
  require_tasks: true
  independent_qa: true
  qa_device_check: "auto"    # auto | always | never
  specs_dir: "_specs"        # ou "docs/specs" (fallback unificado)'
fi

WORKSPACES_BLOCK=""
if [ -f "$HARNESS_YAML_PATH" ] && grep -q '^workspaces:' "$HARNESS_YAML_PATH" && { grep -q 'design_system_dirs:' "$HARNESS_YAML_PATH" || grep -q 'specs_dir:' "$HARNESS_YAML_PATH"; }; then
    WORKSPACES_BLOCK="$(awk '
        { sub(/\r$/, "") }
        /^workspaces:[[:space:]]*$/ { cap=1; print; next }
        cap && /^[a-zA-Z0-9_]+:/ { exit }
        cap { print }
    ' "$HARNESS_YAML_PATH" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')"
fi

if [ -z "$WORKSPACES_BLOCK" ]; then
    if [ "$PROFILE_NAME" = "flutter" ]; then
        WS_PATH="./"
        APP_ABS_PATH="$TARGET_DIR"
        if [ "$RESOLVED_APP_DIR" != "." ]; then
            WS_PATH="$RESOLVED_APP_DIR"
            APP_ABS_PATH="$TARGET_DIR/$RESOLVED_APP_DIR"
        fi
        DS_DIRS_LIST=""
        for cand in "lib/features" "lib/pages" "lib/components" "lib/widgets"; do
            if [ -d "$APP_ABS_PATH/$cand" ]; then
                if [ -n "$DS_DIRS_LIST" ]; then
                    DS_DIRS_LIST="$DS_DIRS_LIST, \"$cand\""
                else
                    DS_DIRS_LIST="\"$cand\""
                fi
            fi
        done
        [ -z "$DS_DIRS_LIST" ] && DS_DIRS_LIST='"lib/features"'
        WORKSPACES_BLOCK="workspaces:
  mobile:
    path: \"$WS_PATH\"
    design_system_dirs: [$DS_DIRS_LIST]
    design_system_ignore: []
    specs_dir: \"_specs\"
    state_management: \"auto\""
    elif [ "$PROFILE_NAME" = "react-native" ]; then
        WORKSPACES_BLOCK='workspaces:
  mobile:
    path: "./"
    specs_dir: "_specs"'
    else
        WORKSPACES_BLOCK='workspaces:
  web:
    path: "./"
    specs_dir: "_specs"'
    fi
fi

SORTED_SKILLS=()
if [ "${#MANAGED_SKILLS[@]}" -gt 0 ]; then
    while IFS= read -r sline; do
        [ -n "$sline" ] && SORTED_SKILLS+=("$sline")
    done < <(printf '%s\n' "${MANAGED_SKILLS[@]}" | LC_ALL=C sort -u)
fi

SORTED_LIBRARY=()
if [ "${#SKILLS_LIBRARY[@]}" -gt 0 ]; then
    while IFS= read -r lline; do
        [ -n "$lline" ] && SORTED_LIBRARY+=("$lline")
    done < <(printf '%s\n' "${SKILLS_LIBRARY[@]}" | LC_ALL=C sort -u)
fi

{
    printf 'version: "%s"\n' "$HARNESS_VERSION"
    printf 'profile: "%s"\n' "$PROFILE_NAME"
    printf '%s\n' "$WORKFLOW_BLOCK"
    printf '%s\n' "$WORKSPACES_BLOCK"
    if [ "${#SELECTED_MCP_KEYS[@]}" -eq 0 ]; then
        printf 'mcp_servers: []\n'
    else
        printf 'mcp_servers:\n'
        for mkey in "${SELECTED_MCP_KEYS[@]}"; do
            printf '  - %s\n' "$mkey"
        done
    fi
    if [ "${#SORTED_SKILLS[@]}" -eq 0 ]; then
        printf 'skills: []\n'
    else
        printf 'skills:\n'
        for skey in "${SORTED_SKILLS[@]}"; do
            printf '  - %s\n' "$skey"
        done
    fi
    if [ "${#SORTED_LIBRARY[@]}" -eq 0 ]; then
        printf 'skills_library: []\n'
    else
        printf 'skills_library:\n'
        for lkey in "${SORTED_LIBRARY[@]}"; do
            printf '  - %s\n' "$lkey"
        done
    fi
} > "$HARNESS_YAML_PATH"

# Gravar .agents/.harness-manifest.json
SKILLS_JSON=""
for idx in "${!SORTED_SKILLS[@]}"; do
    [ "$idx" -gt 0 ] && SKILLS_JSON+=", "
    SKILLS_JSON+="\"${SORTED_SKILLS[$idx]}\""
done

LIBRARY_JSON=""
for idx in "${!SORTED_LIBRARY[@]}"; do
    [ "$idx" -gt 0 ] && LIBRARY_JSON+=", "
    LIBRARY_JSON+="\"${SORTED_LIBRARY[$idx]}\""
done

cat > "$MANIFEST_PATH" <<EOF
{
  "schemaVersion": 1,
  "harnessVersion": "$HARNESS_VERSION",
  "profile": "$PROFILE_NAME",
  "entryFile": "$ENTRY_FILE",
  "source": {
    "type": "$SOURCE_TYPE",
    "repo": "$REPO",
    "branch": "$BRANCH"
  },
  "installedAt": "$INSTALLED_AT",
  "updatedAt": "$NOW_UTC",
  "optionalMcpsEnabled": $WITH_OPTIONAL_MCPS,
  "managedSkills": [$SKILLS_JSON],
  "skillsLibrary": [$LIBRARY_JSON]
}
EOF

echo "✅ Antigravity Harness v5 configurado com sucesso!"
echo "   - Perfil ativo: $PROFILE_NAME"
echo "   - Diretrizes:   $TARGET_ENTRY_FILE"
echo "   - Manifesto:    $MANIFEST_PATH"
echo "   - MCPs opt-in:  $WITH_OPTIONAL_MCPS"
