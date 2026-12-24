# Workflow: Setup Inicial e Onboarding de Projeto (`project-setup`)

**Gatilho:** Criação de novo app/serviço, inicialização de repositório ou onboarding de projeto existente no Harness v5.
**Política de Modelo:** `inherit` (todos os papéis herdam o modelo da IDE).

## 1. Stop Gate & Diagnóstico Inicial
Antes de editar arquivos (**Stop Gate ativo**):
- Detectar stack real (`pubspec.yaml`, `package.json`, monorepo `apps/mobile`), SO e presença de `.agents/harness.yaml` / `.agents/runtime.json`.
- Confirmar com o usuário: perfil (`flutter`, `react-native`, `web-sites`), `specs_dir` (`_specs` ou `docs/specs`), variáveis de ambiente e MCPs opcionais.

## 2. Etapas Padronizadas
1. Executar `setup.ps1` (Windows) ou `init.sh` (Linux/macOS) garantindo:
   - Apenas as 4 skills core em `.agents/skills/` e skills de stack em `.agents/skills_library/`.
   - 10 subagentes canônicos em `.agents/sub_agents/`.
   - `.agents/runtime.json`, `_specs/board.json`, `.agents/PROJECT_BRAIN.md`, `.agents/HARNESS_FEEDBACK.md` e `.worktrees/` no `.gitignore`.
2. Configurar flavors/ambientes (`.env.example` sem segredos reais, `--dart-define-from-file` / `EXPO_PUBLIC_` / `NEXT_PUBLIC_`).
3. Preencher `_references/brand/DESIGN_SYSTEM.md` (se houver UI) e o bloco inicial de `.agents/PROJECT_BRAIN.md` (`memory`).

## 3. Verificação Inicial
- Rodar `.\.agents\scripts\verify.ps1` (Windows) ou `./.agents/scripts/verify.sh` (Linux/macOS) confirmando exit code `0`.
- Registrar decisões iniciais em `.agents/PROJECT_BRAIN.md` e seguir para o primeiro PRD via `executive` + `.agents/workflows/prd.md` (antes de fatiar o Épico 1 em `.agents/workflows/plan.md`).
