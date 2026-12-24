---
name: harness-evolver
description: Ciclo recursivo Propose-Probe-Compose do Google Research Harness² (Task-Level e Harnessing-Level) sobre os 8 componentes c1..c8, atualizando Experience Library, PROJECT_BRAIN.md e skills após falhas ou retrabalho.
category: Meta-Otimização
---

# Skill: Google Harness² Recursive Self-Improvement

Alinhada ao repositório oficial [`upstream/harness2`](../../../upstream/harness2) (`google-research/harness2`), esta skill opera em **dois níveis de recursão** sem alterar pesos do modelo base:

## 1. Mapa dos 8 Componentes Editáveis (`c1..c8`)
| Código | Componente | No `antigravity-harness` | Na superfície Harness² |
|---|---|---|---|
| `c1` | System Prompt | `core/GEMINI.base.md` | `systemprompt.md` (OpenCode) / `AGENTS.md` (Codex) |
| `c2` | Guardrails | `profiles/<stack>/GEMINI.<stack>.md` | `guardrails.md` / `AGENTS.md` |
| `c3` | Memory | `.agents/PROJECT_BRAIN.md` + `.agents/experience/` | `LongTermMEMORY.md` + `EXPERIENCE.md` |
| `c4` | Tool Guidance | `.agents/mcp.json` + `profile.yaml` | `tool_descriptions/tool_guidance.md` |
| `c5` | Subagents | `core/sub_agents/*/AGENT.md` | `sub_agents/<name>/AGENT.md` |
| `c6` | Skills | `core/skills/` + `profiles/<stack>/skills/` | `skills/<name>/SKILL.md` / `.agents/skills/` |
| `c7` | Scripts | `.agents/scripts/verify.{ps1,sh}` + `bridge/scripts/verify_harness.py` | `scripts/<name>.py` |
| `c8` | Plugins / Hooks | Hooks de verificação | `plugin/<name>.ts` / `.codex/hooks.json` |

Respeite sempre os limites de contexto *always-on* do upstream: **24.000 chars** (OpenCode) e **8.000 chars** (Codex).

## 2. Gatilhos Automáticos v5 (`post_prd` e `post_pr_ready`)
Além de falhas no QA/Review, esta skill é acionada automaticamente em dois pontos da esteira (configurados em `.agents/runtime.json` → `auto_evolve_triggers`):
- **Pós-PRD / Pós-SPEC (`post_prd`):** após aprovação do PRD/SPEC pelo usuário, revisar se surgiram novas regras de domínio, ambiguidades recorrentes ou lacunas de segurança e registrar em `.agents/PROJECT_BRAIN.md` ou `.agents/HARNESS_FEEDBACK.md`.
- **Pós-`PR_READY` (`post_pr_ready`):** ao finalizar um card em `PR_READY`, revisar o ciclo (retrabalhos, reprovações de QA/Review/Security) e atualizar a skill correspondente, `.agents/experience/` ou `.agents/HARNESS_FEEDBACK.md` com as lições aprendidas.

## 3. Nível 1 — Task-Level Recursion (`Propose–Probe–Compose`)
Sempre que uma tarefa reprovar no QA Independente, no Gate Humano ou exigir mais de 1 tentativa de autorreparo no `verify.ps1` / `verify.sh`:
1. **PROPOSE**: identifique a lacuna exata nos componentes `c1..c8` (ex.: regra ausente sobre lock SQLite, conversão nula ou token visual) e formule uma edição mínima e focalizada (omitido = herdado).
2. **PROBE**: valide a alteração de forma **contrastiva** na mesma tarefa (comparando trace/testes antes vs. depois, **sem** depender de *ground truth* externo ou notas de avaliador).
3. **COMPOSE**: mantenha apenas as edições que produziram melhora comportamental comprovada e descarte o restante. Revalide com:
   ```bash
   py bridge/harness2_bridge.py validate --profile all --surface both --jinja-safe
   ```

## 4. Nível 2 — Harnessing-Level Recursion (`Experience Library`)
Para que tarefas futuras no mesmo domínio herdem a melhoria:
1. **Registre na Experience Library (`.agents/experience/`):**
   ```bash
   py bridge/harness2_bridge.py record-experience \
     --library-root .agents/experience \
     --domain flutter \
     --task-id TASK-XX \
     --profile flutter \
     --surface opencode \
     --cue "Quando a situação reaparecer" \
     --lesson "Regra acionável adotada" \
     --evidence "Contraste comportamental observado (sem notas/vereditos)" \
     --confidence "high"
   ```
   Isso grava a árvore completa adotada em `harnesses/<task>/harness/`, gera `EXPERIENCE.md` e atualiza `INDEX.md` usando `harness2.core.library.Library` do upstream.
2. **Memória curada & skills locais:** adicione uma subseção `## Armadilhas Conhecidas (Learned Guardrails)` na `SKILL.md` correspondente ou atualize `.agents/PROJECT_BRAIN.md`.
3. **Promoção upstream:** se o aprendizado for reutilizável entre projetos, registre também uma entrada (`Status: pendente`) em `.agents/HARNESS_FEEDBACK.md` indicando o componente alvo.

## 5. Antipadrões Proibidos
- ❌ Gravar notas numéricas, vereditos de grader ou critérios de avaliador externo em `EXPERIENCE.md` (o upstream bloqueia via `assert_tree_has_no_grader_verdicts`).
- ❌ Criar skills sem referenciá-las no texto `always_on` ou em `antigravity-skill-orchestrator` (*dead weight*).
- ❌ Editar arquivos dentro de `upstream/harness2/` diretamente.
