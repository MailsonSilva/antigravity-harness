# PROJECT BRAIN — Memória Curada do Antigravity Harness

> **Regra Anti-Inchaço (Máx. ~60 linhas):** Mantenha apenas blocos curados. Decisões superadas devem ser substituídas ou movidas para `Padrões Depreciados`.

## 1. Visão Geral & Stack
- **Projeto:** `antigravity-harness` (**v5 Modular**, 100% agnóstico de modelo e de IDE/CLI).
- **Foco Principal:** Desenvolvimento Mobile Flutter, React Native (Expo) e Web com SDD (`_specs/SPEC.md`), TDD (`RED → GREEN`), Esteira AI Squad e Studio Kanban (`_specs/board.json`).

## 2. Invariantes Arquiteturais Ativas
1. **SSOT Modular v5:** Toda regra, script, workflow, subagente, template e skill mora em `core/` e `profiles/<stack>/`, materializada nos projetos-alvo via `setup.ps1` ou `init.sh`.
2. **Neutralidade de LLM/IDE:** Nenhum nome fixo de modelo ou fornecedor em `core/`/`profiles/`; todos os papéis usam `inherit`. O arquivo de diretrizes gerado na raiz usa padrão aberto `AGENTS.md` (configurável via `-EntryFile`/`--entry-file`).
3. **Triagem Progressiva:** Máximo de 2 skills carregadas por turno via `core/skills/antigravity-skill-orchestrator/SKILL.md`; apenas 4 skills core em `.agents/skills/` e skills de stack em `.agents/skills_library/`.
4. **Atualização Segura:** `.agents/.harness-manifest.json` controla arquivos gerenciados e `entryFile`; `_specs/`, `_references/`, `.agents/PROJECT_BRAIN.md`, `.agents/experience/` e skills customizadas nunca são sobrescritos.

## 3. Padrões Depreciados / Não Usar
- `upstream/harness2`, `bridge/`, `scripts/sync-upstream.*`, `.gitmodules`, `.agents/scripts/` na raiz do SSOT, `_references/` na raiz do SSOT e hardcodes de `GEMINI.md`/`gemini_file`/`OpenCode`/`Codex`/`invoke_subagent`.
- Instaladores por heredoc (`install.ps1`, `install.sh`), `update.ps1`/`update.sh`, `.agents/rules/`, `.agents/workflows/dev-cycle.yaml` e `_specs/task-board.md`.

## 4. Contratos de Dados, Visual & Persistência
- **Design System (SSOT Visual):** `core/templates/DESIGN_SYSTEM.md` → `_references/brand/DESIGN_SYSTEM.md` (validado por `verify.{ps1,sh}`).
- **Catálogo & Topologia Sincronizados:** `.agents/harness.yaml` espelha `version`, `mcp_servers` e `skills`, preservando `workflow` e `workspaces`.
- **Perfis:** `profiles/<stack>/profile.yaml` (`rules_file: PROFILE.md`, com fallback legado `gemini_file`).
- **Kanban Studio:** `_specs/board.json` (`schemaVersion: 1`, `stateMachine`, `taskTemplate`, `lastModified`).

## 5. Último Handoff & Decisões Recentes (Máx. 5 itens)
- **[2026-12-24]:** Desacoplamento total v5 agnóstico: removidos `upstream/harness2`, `bridge/`, `scripts/` e Python de testes; `AGENTS.base.md` + `PROFILE.md` + `-EntryFile`/`--entry-file` (padrão `AGENTS.md`); linguagem neutra de delegação; validação estrutural pura em Pester (`tests/harness_v5_contract.Tests.ps1`).
- **[2026-12-24]:** Limpeza estrutural do SSOT: scripts movidos para `core/scripts/`, `prd-template.md` para `core/templates/`, `guia-alteracoes-harness-universal.md` para `docs/`; removidas pastas vazias e duplicatas (`_references/`, `.agents/workflows/`, `.agents/mcp.json`, `.agents/memory/`, `apps/`).
- **[2026-12-24]:** Harness **v5.0.0** + Esteira AI Squad: 10 subagentes canônicos (`inherit`), `.agents/skills_library/` sob demanda, workflows `auth-login`/`project-setup`/`ci-cd-pipeline`, gatilhos `post_prd`/`post_pr_ready`, `runtime.json`, `worktree.{ps1,sh}`, validação por `commit_sha` e Circuit Breaker `BLOCKED_ESCALATION` (5 falhas).
- **[2026-12-18]:** Stop Gate Universal (`workflow:` em `.agents/harness.yaml`), Micro-Plano automático, `QA Independente` no SO real e suporte a `owner`/`qaStatus`/`qaEvidence` no `harness-studio.html`.
- **[2026-11-24]:** Consolidada arquitetura modular (`core/` + `profiles/`) com `setup.ps1`/`init.sh` unificados e `harness-studio.html` em `_specs/board.json`.
