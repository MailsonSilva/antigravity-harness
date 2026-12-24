# Guia de Arquitetura — Antigravity Harness (v5 Modular & Agnóstico)

> Documento de referência da arquitetura **v5 Modular**, **100% agnóstica de modelo e de IDE/CLI** (política `inherit`, arquivo de entrada configurável via `-EntryFile`/`--entry-file`, padrão aberto `AGENTS.md`).

---

## 1. Objetivo

Fornecer uma **Fonte Única de Verdade (SSOT)** enxuta e portátil que:
- Concentra todo o conteúdo distribuível em `core/` e `profiles/<stack>/`, materializado nos projetos consumidores via `setup.ps1` (Windows) e `init.sh` (Linux/macOS/WSL).
- Evita inchaço de contexto (*Progressive Disclosure*): consolida diretrizes base + perfil em um único arquivo na raiz (padrão `AGENTS.md`) e mantém apenas as 4 skills core em `.agents/skills/`, carregando skills de stack sob demanda de `.agents/skills_library/` (máximo de 2 por turno/subagente).
- Garante atualizações seguras e idempotentes controladas pelo manifesto `.agents/.harness-manifest.json`.

---

## 2. Componentes Canônicos (`c1..c8`)

| # | Componente | Caminho no Repositório-Fonte | Papel no Projeto Consumidor |
|---|---|---|---|
| `c1` | **System Prompt** | `core/AGENTS.base.md` | Concatenado com `PROFILE.md` no arquivo de entrada (padrão `AGENTS.md`). |
| `c2` | **Guardrails** | `profiles/<stack>/PROFILE.md` | Regras da stack (Flutter, React Native/Expo ou Web). |
| `c3` | **Memory** | `core/templates/{PROJECT_BRAIN,HARNESS_FEEDBACK,EXPERIENCE}.md` | Inicializados em `.agents/` e **preservados** em updates. |
| `c4` | **Tool Guidance** | `profiles/<stack>/profile.yaml` | Declara `aliases`, `rules_file`, `skills` e `mcps` (`default` vs `optional`). |
| `c5` | **Subagents** | `core/sub_agents/*/AGENT.md` (10 papéis) | Copiados para `.agents/sub_agents/`, todos com `inherit`. |
| `c6` | **Skills** | `core/skills/` (4) + `profiles/<stack>/skills/` | Core em `.agents/skills/`; stack em `.agents/skills_library/`. |
| `c7` | **Scripts** | `core/scripts/{verify,worktree}.{ps1,sh}` | Copiados para `.agents/scripts/` (gates multi-stack e Git Worktrees). |
| `c8` | **Workflows & Políticas** | `core/workflows/{plan,orchestrate,auth-login,project-setup,ci-cd-pipeline}.md` | Copiados para `.agents/workflows/`. |

---

## 3. Flags dos Instaladores (`setup.ps1` e `init.sh`)
- **`-Profile` / `<perfil>`**: resolvido dinamicamente via `profiles/*/profile.yaml` (`flutter`/`mobile`, `react-native`/`rn`/`expo`, `web-sites`/`web`).
- **`-EntryFile` / `--entry-file`**: define o arquivo de diretrizes na raiz do projeto-alvo (padrão neutro **`AGENTS.md`**; aceita `GEMINI.md`, `CLAUDE.md` ou outro nome).
- **`-InitApp` / `--init-app`**: scaffolding inicial para projetos Flutter.
- **`-WithOptionalMcps` / `--with-optional-mcps`**: habilita MCPs opcionais.
- **`-AppDir` / `--app-dir`**: define o diretório do app em monorepos.

---

## 4. Regras de Atualização e Preservação
- Backup prévio em `%TEMP%/harness-backup-*` (ou `/tmp/harness-backup-*`).
- Arquivos gerenciados (`<EntryFile>`, `.agents/workflows/*`, `.agents/sub_agents/*`, `.agents/scripts/*`, `.agents/mcp.json`, `.agents/mcp_config.json`, `.agents/COMANDOS.md`, `harness-studio.html`) são atualizados e registrados em `managedFiles`.
- `.agents/PROJECT_BRAIN.md`, `.agents/HARNESS_FEEDBACK.md`, `.agents/experience/*`, `.agents/runtime.json`, `_specs/*`, `_references/*`, `GEMINI.md` legado (quando `entryFile != GEMINI.md`) e skills customizadas são **preservados**.

---

## 5. Validação do Repositório-Fonte
- `Invoke-Pester .\tests\` (Windows / PowerShell 5.1+, **sem dependência de Python**).
- `bash ./tests/verify_gate_contract.sh` (Linux / macOS / Git Bash).

---

## 6. Histórico resumido
| Data | Versão | Alteração |
|---|---|---|
| 2026-10-30 | v2 | Padronização agnóstica inicial (`inherit`). |
| 2026-11-24 | v4.0 | Arquitetura modular `core/` + `profiles/`, `setup.ps1`/`init.sh`, `harness-studio.html` e `_specs/board.json`. |
| 2026-12-24 | v5.0 | Esteira AI Squad, 10 subagentes `inherit`, `skills_library`, `worktree.{ps1,sh}`, validação por `commit_sha` e Circuit Breaker (`retry_count >= 5`). |
| 2026-12-24 | v5.1 | Limpeza do SSOT (`core/scripts/`, remoção de `upstream/harness2`, `bridge/`, `scripts/` e Python) e desacoplamento total de modelo/IDE (`AGENTS.base.md`, `PROFILE.md`, `-EntryFile`/`--entry-file`). |
