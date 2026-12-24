---
name: harness-evolver
description: Ciclo de auto-evolução contínua em 2 níveis (Task-Level e Harnessing-Level) sobre os 8 componentes editáveis do harness (c1..c8), com gatilhos pós-PRD e pós-PR_READY. Use ao analisar falhas recorrentes, encerrar um PRD/SPEC aprovado ou concluir um card em PR_READY.
category: Meta-Engenharia & Evolução Contínua
---

# Skill: Auto-Evolução Contínua (2 Níveis & 8 Componentes)

Esta skill orienta o registro de lições aprendidas e a evolução disciplinada do próprio harness, **100% agnóstica de modelo e de IDE/CLI**.

## 1. Mapa dos 8 Componentes Editáveis (`c1..c8`)
| Código | Componente | Caminho no `antigravity-harness` |
|---|---|---|
| `c1` | System Prompt | `core/AGENTS.base.md` |
| `c2` | Guardrails | `profiles/<stack>/PROFILE.md` |
| `c3` | Memory | `.agents/PROJECT_BRAIN.md` + `.agents/experience/` |
| `c4` | Tool Guidance | `.agents/mcp_config.json` (+ `.agents/mcp.json`) + `profiles/<stack>/profile.yaml` |
| `c5` | Subagents | `core/sub_agents/*/AGENT.md` |
| `c6` | Skills | `core/skills/` + `profiles/<stack>/skills/` |
| `c7` | Scripts | `core/scripts/{verify,worktree}.{ps1,sh}` (`.agents/scripts/` no projeto-alvo) |
| `c8` | Hooks / Políticas | Gatilhos de verificação e CI/CD em `.agents/workflows/` |

Mantenha os arquivos *always-on* sempre enxutos e carregue skills **sob demanda** (máximo de 2 por turno/subagente).

## 2. Gatilhos Automáticos v5 (`post_prd` e `post_pr_ready`)
Além de falhas no QA/Review, esta skill é acionada automaticamente em dois pontos da esteira (configurados em `.agents/runtime.json` → `auto_evolve_triggers`):
- **Pós-PRD / Pós-SPEC (`post_prd`):** após aprovação do PRD/SPEC pelo usuário, revisar se surgiram novas regras de domínio, ambiguidades recorrentes ou lacunas de segurança e registrar em `.agents/PROJECT_BRAIN.md` ou `.agents/HARNESS_FEEDBACK.md`.
- **Pós-`PR_READY` (`post_pr_ready`):** ao finalizar um card em `PR_READY`, revisar o ciclo (retrabalhos, reprovações de QA/Review/Security) e atualizar a skill correspondente, `.agents/experience/` ou `.agents/HARNESS_FEEDBACK.md` com as lições aprendidas.

## 3. Nível 1 — Task-Level Recursion (`Propose–Probe–Compose`)
Quando um bug difícil, retrabalho de QA ou falha recorrente ocorrer em uma tarefa:
1. **Propose:** isole a causa raiz (`diff`, stack trace, log) e formule a menor alteração de harness capaz de impedir a reincidência (escolha o componente `c1..c8` certo).
2. **Probe:** valide a hipótese no ambiente real (`verify.ps1`/`verify.sh` + testes automatizados) em vez de apenas opinar.
3. **Compose:** integre apenas a mudança validada com evidência, mantendo zero conflito com as demais regras.

## 4. Nível 2 — Harnessing-Level Recursion (Experience Library)
Transforme descobertas de execução em memória reutilizável seguindo o template `core/templates/EXPERIENCE.md` (copiado para `.agents/experience/EXPERIENCE.template.md` no projeto-alvo):
- Cada entrada em `.agents/experience/<perfil>/harnesses/<task-id>/EXPERIENCE.md` deve conter obrigatoriamente:
  - `cue`: gatilho exato que indica quando a lição se aplica.
  - `lesson`: regra prática e acionável (sem generalidades).
  - `evidence`: comando executado, saída/exit code ou `commit_sha` que comprova a lição.
- Mantenha um índice enxuto (`.agents/experience/INDEX.md`) para busca progressiva antes de planejar novas features.

## 5. Promoção Segura (Projeto → Repositório-Fonte)
1. **Evidência real obrigatória:** nunca proponha alteração de skill ou regra sem erro reproduzível ou retrabalho documentado.
2. **Memória curada & skills locais:** adicione uma subseção `## Armadilhas Conhecidas (Learned Guardrails)` na `SKILL.md` correspondente ou atualize `.agents/PROJECT_BRAIN.md`.
3. **Fila de promoção:** registre melhorias generalizáveis em `.agents/HARNESS_FEEDBACK.md` (`Status: pendente`).
4. **Validação no repositório-fonte:** ao promover para `core/` ou `profiles/`, execute `Invoke-Pester .\tests\` e `bash ./tests/verify_gate_contract.sh` e confirme exit code `0`.
