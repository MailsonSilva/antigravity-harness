#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
INIT_SH="$REPO_ROOT/init.sh"
VERIFY_SH="$REPO_ROOT/.agents/scripts/verify.sh"

FAILURES=0
TMP_DIRS=()

cleanup() {
    for d in "${TMP_DIRS[@]:-}"; do
        if [ -n "$d" ] && [ -d "$d" ]; then
            rm -rf "$d"
        fi
    done
}
trap cleanup EXIT

fail() {
    echo "❌ FAIL: $1" >&2
    FAILURES=$((FAILURES + 1))
}

pass() {
    echo "✔ PASS: $1"
}

echo "=== 1. Validando sintaxe Bash (bash -n) ==="
if bash -n "$INIT_SH" && bash -n "$VERIFY_SH"; then
    pass "bash -n init.sh e verify.sh"
else
    fail "Erro de sintaxe em init.sh ou verify.sh"
fi

echo "=== 2. Testando init.sh flutter (paridade de catalogo e upgrade seguro) ==="
TMP_INSTALL="$(mktemp -d)"
TMP_DIRS+=("$TMP_INSTALL")

# Pre-popular estado local + sobras legadas v3 para validar upgrade
mkdir -p "$TMP_INSTALL/_specs" "$TMP_INSTALL/.agents/rules" "$TMP_INSTALL/.agents/workflows" "$TMP_INSTALL/.agents/skills/custom-local-skill" "$TMP_INSTALL/_references/brand"
printf '{"schemaVersion":1,"lastModified":"2026-12-01T00:00:00Z","columns":{"backlog":[{"id":"B-1"}]}}' > "$TMP_INSTALL/_specs/board.json"
printf '# TASK BOARD LEGADO' > "$TMP_INSTALL/_specs/task-board.md"
printf '# SPEC LOCAL' > "$TMP_INSTALL/_specs/SPEC.md"
printf '# BRAIN LOCAL' > "$TMP_INSTALL/.agents/PROJECT_BRAIN.md"
printf '# FEEDBACK LOCAL' > "$TMP_INSTALL/.agents/HARNESS_FEEDBACK.md"
printf '# DESIGN LOCAL' > "$TMP_INSTALL/_references/brand/DESIGN_SYSTEM.md"
printf '# CUSTOM SKILL' > "$TMP_INSTALL/.agents/skills/custom-local-skill/SKILL.md"
printf 'legacy' > "$TMP_INSTALL/.agents/rules/web.md"
printf 'legacy' > "$TMP_INSTALL/.agents/rules/global.md"
printf 'legacy' > "$TMP_INSTALL/.agents/workflows/dev-cycle.yaml"
cat > "$TMP_INSTALL/.agents/harness.yaml" <<'EOF'
version: "3.3-google-antigravity"
profile: "flutter"
workflow:
  stop_gate: "medium_and_large"
  require_plan: true
  require_tasks: true
  independent_qa: true
  qa_device_check: "never"
  specs_dir: "docs/specs"
workspaces:
  mobile:
    path: "./"
    design_system_dirs: ["lib/pages"]
    design_system_ignore: []
    specs_dir: "docs/specs"
    state_management: "provider"
mcp_servers:
  - google_stitch
skills:
  - web_performance_seo
EOF

"$INIT_SH" flutter "$TMP_INSTALL" >/dev/null

if [ -f "$TMP_INSTALL/.agents/rules/web.md" ] || [ -f "$TMP_INSTALL/.agents/workflows/dev-cycle.yaml" ]; then
    fail "Sobras legadas v3 (.agents/rules/web.md ou dev-cycle.yaml) nao foram removidas"
else
    pass "Sobras legadas v3 removidas no upgrade"
fi

if [ ! -f "$TMP_INSTALL/.agents/harness.yaml" ]; then
    fail ".agents/harness.yaml nao foi gerado pelo init.sh"
else
    if grep -q 'version: "4.1.0"' "$TMP_INSTALL/.agents/harness.yaml" \
        && grep -q 'stop_gate: "medium_and_large"' "$TMP_INSTALL/.agents/harness.yaml" \
        && grep -q 'qa_device_check: "never"' "$TMP_INSTALL/.agents/harness.yaml" \
        && grep -q 'design_system_dirs: \["lib/pages"\]' "$TMP_INSTALL/.agents/harness.yaml" \
        && grep -q 'specs_dir: "docs/specs"' "$TMP_INSTALL/.agents/harness.yaml" \
        && ! grep -q 'web_performance_seo' "$TMP_INSTALL/.agents/harness.yaml"; then
        pass ".agents/harness.yaml sincronizado em 4.1.0 preservando workflow e workspaces customizados"
    else
        fail ".agents/harness.yaml divergente apos init.sh"
    fi
fi

if [ "$(cat "$TMP_INSTALL/_specs/board.json")" = '{"schemaVersion":1,"lastModified":"2026-12-01T00:00:00Z","columns":{"backlog":[{"id":"B-1"}]}}' ] \
    && [ -f "$TMP_INSTALL/_specs/task-board.md" ] \
    && [ "$(cat "$TMP_INSTALL/.agents/PROJECT_BRAIN.md")" = '# BRAIN LOCAL' ] \
    && [ "$(cat "$TMP_INSTALL/.agents/skills/custom-local-skill/SKILL.md")" = '# CUSTOM SKILL' ]; then
    pass "Estado local, task-board.md legado e skill customizada preservados"
else
    fail "Estado local ou skill customizada foi sobrescrito no upgrade"
fi

echo "=== 3. Testando verify.sh em projeto legado sem lib/features/ ==="
TMP_LEGACY="$(mktemp -d)"
TMP_DIRS+=("$TMP_LEGACY")
mkdir -p "$TMP_LEGACY/lib/pages"
cat > "$TMP_LEGACY/pubspec.yaml" <<'EOF'
name: legacy_fixture_bash
publish_to: none
environment:
  sdk: ">=3.0.0 <4.0.0"
EOF
cat > "$TMP_LEGACY/lib/pages/home_page.dart" <<'EOF'
class HomePage {
  int colorValue() => const Color(0xFF123456).value;
}

class Color {
  const Color(this.value);
  final int value;
}
EOF

set +e
OUT_COLOR="$("$VERIFY_SH" --skip-tests --skip-format --app-path "$TMP_LEGACY" 2>&1)"
RC_COLOR=$?
set -e

if [ "$RC_COLOR" -eq 1 ] && echo "$OUT_COLOR" | grep -q "lib/pages/home_page.dart:2:"; then
    pass "verify.sh detecta Color(0x...) em lib/pages/home_page.dart sem lib/features/"
else
    fail "verify.sh nao detectou Color(0x...) em lib/pages/ (rc=$RC_COLOR)"
fi

mkdir -p "$TMP_LEGACY/.agents"
cat > "$TMP_LEGACY/.agents/harness.yaml" <<'EOF'
version: "4.0.0"
profile: "flutter"
workspaces:
  mobile:
    path: "./"
    design_system_dirs: ["lib/pages"]
    design_system_ignore: ["lib/pages/home_page.dart"]
EOF

if "$VERIFY_SH" --skip-tests --skip-format --app-path "$TMP_LEGACY" >/dev/null 2>&1; then
    pass "verify.sh aprova arquivo listado em design_system_ignore"
else
    fail "verify.sh rejeitou arquivo listado em design_system_ignore"
fi

rm -f "$TMP_LEGACY/.agents/harness.yaml"
cat > "$TMP_LEGACY/lib/pages/home_page.dart" <<'EOF'
class HomePage {
  int colorValue() => Colors.transparent;
}

class Colors {
  static const int transparent = 0;
}
EOF

if "$VERIFY_SH" --skip-tests --skip-format --app-path "$TMP_LEGACY" >/dev/null 2>&1; then
    pass "verify.sh aprova Colors.transparent"
else
    fail "verify.sh falhou com Colors.transparent"
fi

printf 'class   HomePage  {   int   x()  =>   1 ;  }\n' > "$TMP_LEGACY/lib/pages/home_page.dart"
if "$VERIFY_SH" --skip-tests --app-path "$TMP_LEGACY" >/dev/null 2>&1; then
    fail "verify.sh deveria falhar em codigo mal formatado sem --skip-format"
else
    pass "verify.sh falha em codigo mal formatado sem --skip-format"
fi

if "$VERIFY_SH" --skip-tests --skip-format --app-path "$TMP_LEGACY" >/dev/null 2>&1; then
    pass "verify.sh aprova com --skip-format"
else
    fail "verify.sh falhou mesmo com --skip-format"
fi

if [ "$FAILURES" -gt 0 ]; then
    echo "❌ Total de falhas: $FAILURES" >&2
    exit 1
fi
echo "🎉 Todos os testes Bash passaram!"
