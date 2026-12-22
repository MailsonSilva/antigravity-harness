# Workflow: Orquestração e Execução Concorrente (`orchestrator` / `worker` / `qa-independent`)

**Política de Modelo**: `inherit` (todos os papéis herdam o modelo escolhido na IDE Antigravity).
**Coordenador**: `orchestrator` (decomposição em ondas TDD, board e revisão de diffs).
**Workers**: `worker` (execução atômica, pontual e paralela).
**Verificador**: `qa-independent` (2º agente limpo, somente verificação no SO real).
**Pré-requisito**: Plano (Micro-Plano inline ou `<specs_dir>/SPEC.md`) aprovado explicitamente pelo usuário no Stop Gate (`workflow.specs_dir` em `.agents/harness.yaml`, fallback `workspaces.*.specs_dir`, padrão `_specs`).

---

## 1. Papel do Orquestrador & Tasks Obrigatórias
Assim que o plano for aprovado e **antes** da 1ª edição de código:
1. **Checklist vivo no chat:** inicializar a ferramenta de steps/tasks (ex.: `update_steps`) cobrindo: `Plano aprovado` → `Tasks no board` → `Testes RED` → `Implementação GREEN` → `QA Independente no SO` → `Fechamento`.
2. **Board persistente (`<specs_dir>/board.json`):** criar/sincronizar as tarefas `TASK-XX` (`schemaVersion: 1`, `lastModified` ISO-8601) com os campos compatíveis com `harness-studio.html`:
   - `id`: `"TASK-XX"`
   - `title`: título curto e objetivo
   - `column`: `"backlog"` → `"red"` → `"green"` → `"review"` → `"done"`
   - `owner`: `"author"` | `"worker"` | `"qa-independent"`
   - `qaStatus`: `"pending"` | `"approved"` | `"rejected"` (opcional retrocompatível)
   - `qaEvidence`: comando executado + exit code (opcional retrocompatível)
   - `updatedAt`: ISO-8601
3. **Proibição de salto:** é proibido mover uma task diretamente de `backlog` ou `green` para `done` sem passar por `review` (onde ocorre o QA Independente).
4. **Ondas TDD baseadas em dependências:**
   - **Onda 1 (Base & Contratos)**: Entidades de Domínio, Interfaces de Repositório, Migrations ou Schemas de Dados.
   - **Onda 2 (Fase RED — TDD First)**: Testes unitários/widget mapeados 1:1 dos critérios da SPEC/Micro-Plano e confirmação da falha inicial (mover para `"red"`).
   - **Onda 3 (Fase GREEN — Implementação Paralela)**: Implementação mínima para passar nos testes da Onda 2 (mover para `"green"` e, ao concluir, para `"review"`).
   - **Onda 4 (QA Independente no SO Real)**: Despacho obrigatório do 2º agente limpo (`Role: "QA Independente"`, `Workspace: "inherit"`) antes de mover para `"done"`.

---

## 2. Protocolo de Despacho para Subagentes Worker (Ondas 1–3)

Para cada tarefa elegível da onda atual:
1. Invoque um subagente via `invoke_subagent` com `TypeName: "self"` (ou `"research"` para exploração), `Model: "inherit"`, e `Workspace: "branch"`/`"share"` ou `"inherit"` (quando arquivos forem estritamente disjuntos).
2. Forneça um briefing focado:
   ```markdown
   Você é um worker executor para a tarefa: [TASK-ID: Nome].
   Arquivos alvo:
   - [caminho/do/arquivo_1]

   Guardrails Negativos (Não Tocar):
   - [arquivos/módulos fora de escopo]

   Instruções:
   - Leia `.agents/skills/<skill>/SKILL.md` antes de executar (se aplicável).
   - Implemente estritamente o escopo solicitado sem alterar arquivos fora do alvo.
   - Siga as regras em GEMINI.md.
   - Execute o teste unitário local correspondente antes de reportar.
   - Retorne apenas a lista de arquivos criados/modificados e o resultado do teste.
   ```

---

## 3. Onda 4 — QA Independente no SO Real (Autor ≠ Verificador)

Quando as tarefas estiverem em `review` (e `workflow.independent_qa: true` em `.agents/harness.yaml`), o Orquestrador **deve** despachar um 2º agente limpo via `invoke_subagent`:
- `TypeName`: `"self"`
- `Role`: `"QA Independente"`
- `Workspace`: `"inherit"` (lê exatamente o estado real do workspace após as edições, no mesmo SO do usuário).

### Prompt Canônico do QA Independente
```markdown
Você é o agente QA Independente (somente verificação).
Você está PROIBIDO de editar arquivos de produção em `lib/` ou mascarar testes para fazê-los passar.

Objetivo / Critérios de Aceitação:
- [Dado / Quando / Então]

Arquivos esperados no escopo:
- [lista de arquivos]

Guardrails Negativos (Não Tocar):
- [arquivos/módulos fora de escopo]

Política de device: qa_device_check = [auto | always | never]

Instruções obrigatórias:
1. Nível 1 (Host OS — Obrigatório):
   - Windows: execute `.\.agents\scripts\verify.ps1` (com `-SkipFormat` somente se explicitamente autorizado).
   - Linux/macOS: execute `./.agents/scripts/verify.sh`.
   - Execute `git status --short` e `git diff --stat` e valide que nenhum Guardrail Negativo foi violado.
2. Nível 2 (Condicional — Device/AVD):
   - Somente se `qa_device_check` for `auto` ou `always` e houver mudança crítica de UI/navegação/persistência:
   - Verifique `pubspec.yaml` antes de exigir `integration_test` ou `patrol`.
   - Rode `adb devices` / `flutter devices`; se não houver device/AVD conectado em modo `auto`, registre exatamente: "Nível 2 não executado: nenhum device/AVD conectado". Nunca finja execução.
3. Emita exclusivamente o relatório no formato abaixo.

### Laudo QA Independente
- **Veredito:** `APROVADO` | `REPROVADO`
- **SO / Ambiente:** [Windows PowerShell 5.1 / Linux / macOS] | Device/AVD: [id ou "nenhum"]
- **Comandos executados (com exit code):**
  - `.\.agents\scripts\verify.ps1` → exit `0`
  - `git diff --stat` → apenas arquivos no escopo? [SIM/NÃO]
- **Critérios de Aceitação:**
  - [Critério 1]: PASS / FAIL — evidência
- **Violação de Guardrails Negativos:** Nenhuma | [listar arquivos]
- **Bloqueios / Falhas (se REPROVADO):** stack trace / arquivo:linha / reprodução mínima
```

### Loop de Retorno e Limite de Segurança
- Se **`Veredito: APROVADO`**: atualizar `qaStatus: "approved"`, `qaEvidence` (resumo + exit code), `owner: "qa-independent"`, `updatedAt` e mover para `"done"` em `<specs_dir>/board.json`.
- Se **`Veredito: REPROVADO`**: atualizar `qaStatus: "rejected"`, registrar motivo em `qaEvidence`/`feedback`, **mover a task de `review` de volta para `red`/`green`**, corrigir (ou despachar worker corretivo) e **re-executar um novo agente `QA Independente`**.
- **Escalonamento obrigatório:** após **2 reprovações consecutivas** na mesma task, pare o loop automático e escale ao usuário com o diagnóstico e os laudos coletados.

---

## 4. Conclusão da Entrega
Quando todas as tarefas tiverem `Veredito: APROVADO` e estiverem em `done`:
1. Atualizar o checklist da `<specs_dir>/SPEC.md` (se existir), confirmar `<specs_dir>/board.json` sincronizado (`lastModified`), atualizar o checklist vivo no chat e atualizar `Último Handoff & Decisões Recentes` em `.agents/PROJECT_BRAIN.md`.
2. **Retroalimentação Obrigatória (`harness-evolver`)**: sempre que houver retrabalho, reprovação de QA ou armadilha recorrente, registrar uma entrada (`Status: pendente`) em `.agents/HARNESS_FEEDBACK.md`.
3. Apresentar ao usuário o relatório final contendo: arquivos alterados, resumo do `Laudo QA Independente` (exit code 0) e próximos passos.
