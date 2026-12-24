# Workflow: Orquestração AI Squad (`orchestrator` / `worker` / `qa-independent` / `reviewer`)

**Política de Modelo**: `inherit` (todos os papéis herdam o modelo escolhido na IDE/CLI em uso; configurável em `.agents/runtime.json`).
**Coordenador**: `orchestrator` (fila, WIP, ondas TDD, worktrees e máquina de estados).
**Workers**: `worker` (execução atômica, isolada em Git Worktree).
**Verificadores**: `qa-independent` e `reviewer` (agentes independentes, somente verificação; `worker != qa-independent != reviewer`).
**Pré-requisito**: Plano (Micro-Plano inline ou `<specs_dir>/SPEC.md`) aprovado explicitamente pelo usuário no Stop Gate (`workflow.specs_dir` em `.agents/harness.yaml`, fallback `workspaces.*.specs_dir`, padrão `_specs`).

---

## 1. Papel do Orquestrador, WIP & Máquina de Estados
Assim que o plano for aprovado e **antes** da 1ª edição de código:
1. **Ler `.agents/runtime.json`:** respeitar `max_concurrent_agents` (padrão `10`), `wip_limits` (`worker: 3`, `qa-independent: 2`, `reviewer: 2`), `max_consecutive_rejections` (padrão `5`) e `worktree_root` (padrão `.worktrees`).
2. **Checklist vivo no chat:** inicializar a ferramenta de steps/tasks (ex.: `update_steps`) cobrindo: `Plano aprovado` → `Tasks no board` → `Testes RED` → `Implementação GREEN` → `QA Independente + Review` → `PR_READY`.
3. **Board persistente (`<specs_dir>/board.json`):** criar/sincronizar as tarefas `TASK-XX` (`schemaVersion: 1`, `lastModified` ISO-8601) preservando compatibilidade com `harness-studio.html`:
   - Campos Studio (`schemaVersion: 1`): `id`, `title`, `column` (`"backlog"` → `"red"` → `"green"` → `"review"` → `"done"`), `owner` (`"author"` | `"worker"` | `"qa-independent"` | `"reviewer"`), `qaStatus` (`"pending"` | `"approved"` | `"rejected"`), `qaEvidence`, `updatedAt`.
   - Campos Esteira AI Squad: `state`, `difficulty` (`"low"` | `"medium"` | `"high"`), `priority` (`"P1"` | `"P2"` | `"P3"`), `branch` (`"squad/<card-id>"`), `worktree` (`".worktrees/<card-id>"`), `commit_sha`, `qa_status`, `qa_sha`, `review_status`, `review_sha` e `retry_count` (inicia em `0`).
   - **Ordem escolhida no Stop Gate:** respeite o recorte/ordem de `TASK-XX` definido pelo usuário na aprovação (ex.: executar apenas um subconjunto ou priorizar por dificuldade/dependência); caso não especificado, siga a ordem da matriz de `<specs_dir>/SPEC.md`.
4. **Máquina de Estados Obrigatória (mapeada sobre `column`):**
   - `TODO` (`backlog`): card criado aguardando refinamento.
   - `REFINING` (`backlog`): `architect` fecha dúvidas de negócio, Guardrails Negativos e critérios verificáveis.
   - `IN_DEV` (`red` / `green`): worktree criada (`worktree.ps1 create <card-id>` / `worktree.sh create <card-id>`); `worker` executa `RED → GREEN` isoladamente.
   - `DEV_READY` (`green`): `worker` commita na branch `squad/<card-id>` e registra o novo `commit_sha`. **Qualquer novo `commit_sha` invalida automaticamente `qa_status` e `review_status` (volta para `"pending"` e limpa `qa_sha`/`review_sha`).**
   - `IN_VALIDATION` (`review`): `qa-independent` e `reviewer` distintos de `worker` validam exatamente o `commit_sha` atual.
   - `PR_READY` (`done`): estado final da esteira somente quando `qa_status == "approved"`, `qa_sha == commit_sha`, `review_status == "REVIEW_APPROVED"` e `review_sha == commit_sha`. **Merge e deploy ficam fora da esteira (decisão humana).**
   - `BLOCKED_ESCALATION` (`review`): acionado automaticamente quando `retry_count >= 5` (5 reprovações consecutivas).
5. **Proibição de salto:** é proibido mover uma task diretamente de `backlog` ou `green` para `done` sem passar por `review` (`IN_VALIDATION`).

---

## 2. Protocolo de Isolamento & Despacho para Subagentes Worker (`IN_DEV`)

1. Criar worktree exclusiva antes de despachar o `worker` (`1 card = 1 branch = 1 worktree`):
   - Windows: `.\.agents\scripts\worktree.ps1 create <card-id>`
   - Linux/macOS: `./.agents/scripts/worktree.sh create <card-id>`
2. Delegue para um subagente isolado (recurso nativo da sua IDE/CLI, perfil `execução` ou `pesquisa`, herdando o modelo ativo), respeitando `wip_limits.worker`:
   ```markdown
   Você é um worker executor para a tarefa: [TASK-ID: Nome].
   Worktree isolada: .worktrees/<card-id> (branch squad/<card-id>)
   Arquivos alvo:
   - [caminho/do/arquivo_1]

   Guardrails Negativos (Não Tocar):
   - [arquivos/módulos fora de escopo]

   Instruções:
   - Leia `.agents/skills/<skill>/SKILL.md` antes de executar (máx. 2 skills).
   - Implemente estritamente dentro da worktree e dos arquivos alvo.
   - Siga as regras do arquivo de diretrizes na raiz (`AGENTS.md` ou valor configurado em `-EntryFile`/`--entry-file`) e execute o teste local antes de commitar.
   - Retorne arquivos alterados, resultado do teste e o novo `commit_sha`.
   ```
3. Ao receber o novo `commit_sha`, atualizar o card para `DEV_READY` e **invalidar** `qa_status`/`review_status` (`"pending"`) se `commit_sha != qa_sha` ou `commit_sha != review_sha`.

---

## 3. Onda 4 — Validação Independente (`IN_VALIDATION`: `qa-independent` + `reviewer`)

Separação obrigatória: **`worker != qa-independent != reviewer`**. Quando o card entrar em `IN_VALIDATION` (`column: "review"`), despache dois agentes limpos (podem rodar em paralelo respeitando `wip_limits`):

### 3.1. Subagente `qa-independent`
- Perfil: `execução` (somente verificação), `Role`: `QA Independente`, modo compartilhado (lê a worktree `.worktrees/<card-id>` no SO real).
```markdown
Você é o agente QA Independente (somente verificação).
Você está PROIBIDO de editar arquivos de produção em `lib/` ou mascarar testes para fazê-los passar.

Card / Worktree / Commit: [TASK-ID] | .worktrees/<card-id> | commit_sha: <sha>
Critérios de Aceitação: [Dado / Quando / Então]
Arquivos esperados no escopo: [lista de arquivos]
Guardrails Negativos (Não Tocar): [arquivos/módulos fora de escopo]
Política de device: qa_device_check = [auto | always | never]

Instruções obrigatórias:
1. Nível 1 (Host OS — Obrigatório):
   - Windows: execute `.\.agents\scripts\verify.ps1` (com `-SkipFormat` somente se explicitamente autorizado).
   - Linux/macOS: execute `./.agents/scripts/verify.sh`.
   - Execute `git status --short`, `git diff --stat` e valide que `git rev-parse HEAD` == `commit_sha`.
2. Nível 2 (Condicional — Device/AVD):
   - Somente se `qa_device_check` for `auto` ou `always` e houver mudança crítica de UI/navegação/persistência:
   - Verifique `pubspec.yaml` antes de exigir `integration_test` ou `patrol`.
   - Rode `adb devices` / `flutter devices`; se não houver device/AVD conectado em modo `auto`, registre exatamente: "Nível 2 não executado: nenhum device/AVD conectado". Nunca finja execução.
3. Emita exclusivamente o relatório no formato abaixo.

### Laudo QA Independente
- **Veredito:** `APROVADO` | `REPROVADO`
- **Commit SHA validado:** `<sha>`
- **SO / Ambiente:** [Windows PowerShell 5.1 / Linux / macOS] | Device/AVD: [id ou "nenhum"]
- **Comandos executados (com exit code):**
  - `.\.agents\scripts\verify.ps1` → exit `0`
  - `git diff --stat` → apenas arquivos no escopo? [SIM/NÃO]
- **Critérios de Aceitação:**
  - [Critério 1]: PASS / FAIL — evidência
- **Violação de Guardrails Negativos:** Nenhuma | [listar arquivos]
- **Bloqueios / Falhas (se REPROVADO):** stack trace / arquivo:linha / reprodução mínima
```

### 3.2. Subagente `reviewer`
- Perfil: `execução` (somente verificação), `Role`: `Code Reviewer`, modo compartilhado (lê a worktree `.worktrees/<card-id>`, seguindo `core/sub_agents/reviewer/AGENT.md`).
- Revisa escopo, segurança, regressão e caça-testes falsos positivos no `commit_sha` alvo.
- Emite `REVIEW_APPROVED` ou `REVIEW_REJECTED` atrelado ao `commit_sha` (`review_status` e `review_sha`).

### Loop de Retorno e Circuit Breaker (`retry_count >= 5`)
- **Aprovado para `PR_READY`:** somente quando `qa_status == "approved"` (`qa_sha == commit_sha`) **e** `review_status == "REVIEW_APPROVED"` (`review_sha == commit_sha`). Atualizar `qaStatus: "approved"`, `qaEvidence`, `owner: "qa-independent"`, `updatedAt`, `state: "PR_READY"`, `column: "done"`.
- **Reprovado (`REPROVADO` ou `REVIEW_REJECTED`):** incrementar `retry_count`, atualizar `qaStatus: "rejected"` / `review_status`, registrar motivo em `qaEvidence`/`feedback`, **mover o card de volta para `IN_DEV` (`red`/`green`)** para correção e re-executar novos `qa-independent` + `reviewer` sobre o novo `commit_sha`.
- **Circuit Breaker obrigatório:** após **5 reprovações consecutivas** (`retry_count >= 5`), mover o card para `BLOCKED_ESCALATION`, parar o loop automático e escalar ao operador humano perguntando se deve fatiar a tarefa ou tentar novamente.

---

## 4. Conclusão da Entrega (`PR_READY`) & Gatilho Pós-`PR_READY`
Quando todas as tarefas atingirem `PR_READY` (com `qa_sha == review_sha == commit_sha`):
1. Atualizar o checklist da `<specs_dir>/SPEC.md` (se existir), confirmar `<specs_dir>/board.json` sincronizado (`lastModified`), atualizar o checklist vivo no chat e acionar `memory` para sincronizar `Último Handoff & Decisões Recentes` em `.agents/PROJECT_BRAIN.md`.
2. **Auto-Evolução Pós-`PR_READY` (`harness-evolver`)**: disparar obrigatoriamente o gatilho `post_pr_ready` para revisar o ciclo e atualizar skills, fluxos, `.agents/experience/` ou `.agents/HARNESS_FEEDBACK.md` (`Status: pendente`) com as lições aprendidas.
3. **Humano no comando final:** não execute `merge` nem deploy em produção automaticamente; informe o operador humano com resumo de arquivos alterados, `commit_sha`, `Laudo QA Independente`, resultado do `reviewer` e status `PR_READY`.
