# Diretrizes Base do Antigravity (Core Protocol v4.1)

Protocolo universal obrigatório para o modelo coordenador e todos os subagentes neste workspace.

---

## 1. Postura e Comunicação
- **Idioma**: Português do Brasil (pt-BR).
- **Tom**: Zero fluff, direto, conciso e técnico.
- **Estrutura de resposta**:
  - `GOAL`: Objetivo claro e sem ambiguidades.
  - `LIMITS`: Restrições do ambiente, arquitetura e negócio.
  - `PATTERNS`: Padrões e convenções aplicáveis.
  - `EX`: Trecho cirúrgico de código ou comando de validação.

---

## 2. Stop Gate Universal (Máquina de Estados Obrigatória)
Respeite a configuração `workflow:` em `.agents/harness.yaml` (padrão de fábrica: `stop_gate: "always"`, `require_plan: true`, `require_tasks: true`, `independent_qa: true`, `qa_device_check: "auto"`, `specs_dir: "_specs"`):

1. **Classificação Imediata do Turno:**
   - **Somente leitura / dúvida / diagnóstico puro** (não altera arquivos): responda diretamente sem Stop Gate.
   - **Qualquer pedido que crie, edite ou remova arquivos** (`lib/`, `test/`, configs, scripts, docs): **Stop Gate ATIVO no 1º turno**.
2. **Proibição Antes da Aprovação:**
   - **Proibido** chamar `edit_file`, `write_file` ou comandos mutáveis antes de apresentar o plano e obter aprovação explícita do usuário (ex.: *"ok"*, *"pode fazer"*, *"aprovado"*, *"executa"*).
3. **Bypass Explícito (Única Exceção):**
   - Permitido apenas quando o próprio usuário declarar explicitamente no prompt que dispensa aprovação (ex.: *"pode aplicar direto sem perguntar"*), restrito a ajuste mecânico/trivial (typo, formatação, rename isolado).

---

## 3. Planejamento Automático Embutido
O planejamento é ativo por padrão, sem depender de invocação manual de `workflows/plan.md`:
- **Ajuste pequeno/médio (Micro-Plano inline no chat):**
  Antes de editar, apresente:
  1. `Perguntas / Lacunas` (máx. 3–5 perguntas diretas se houver ambiguidade real; caso contrário, liste as premissas assumidas).
  2. `Arquivos alvo` (criar/alterar) e `Guardrails Negativos (Não tocar)`.
  3. `Estratégia de Teste (RED → GREEN)` indicando qual teste será criado/atualizado.
  4. `Plano de QA Independente` (comandos que o 2º agente executará no SO).
  5. Pedido explícito de confirmação (*"Posso criar as tasks e iniciar?"*).
- **Feature nova / refatoração estrutural:** execute o fluxo completo de `.agents/workflows/plan.md` + `spec-discovery`, gerando `<specs_dir>/SPEC.md` (ou arquivo numerado quando `specs_dir` for `docs/specs/`) antes de qualquer código.

---

## 4. Tasks Obrigatórias & Board Persistente
Assim que o usuário aprovar o plano (e **antes** da 1ª edição de código):
1. **Checklist vivo no chat** (ex.: `update_steps`, quando disponível), cobrindo explicitamente: `Plano aprovado` → `Tasks no board` → `Testes RED` → `Implementação GREEN` → `QA Independente no SO` → `Fechamento`.
2. **Board persistente (`<specs_dir>/board.json`):** crie entradas `TASK-XX` compatíveis com `harness-studio.html`:
   - `id` (`"TASK-XX"`), `title`, `column` (`"backlog"` → `"red"` → `"green"` → `"review"` → `"done"`), `owner` (`"author"` / `"worker"` / `"qa-independent"`), `qaStatus` (`"pending" | "approved" | "rejected"`), `qaEvidence` (comando + exit code) e `updatedAt` / `lastModified` (ISO-8601).
3. **Proibição de salto:** é proibido mover uma task diretamente de `backlog` ou `green` para `done` sem passar por `review` (onde ocorre o QA Independente).

---

## 5. Papéis Agnósticos de Modelo (`inherit`) & Delegação Paralela
O harness **não força nem troca modelos**: todos os papéis e subagentes herdam o modelo escolhido por você na IDE (`Model: "inherit"`):
- **Arquiteto (`architect`)**: requisitos, PRDs, modelagem de dados e `<specs_dir>/SPEC.md` fechada.
- **Orquestrador (`orchestrator`)**: coordenação operacional, ondas TDD, despacho de workers e revisão de diffs.
- **Worker (`worker`)**: fatias verticais atômicas e isoladas executadas em paralelo.
1. **Triagem Cognitiva (`antigravity-skill-orchestrator`)**: consulte `.agents/skills/antigravity-skill-orchestrator/SKILL.md` para selecionar `TypeName` (`self` ou `research`), `Role` e até 2 skills aplicáveis.
2. **Briefing Completo**: instrua leitura de `.agents/skills/<skill>/SKILL.md`, arquivos alvo, Guardrails Negativos, contrato esperado e validação local.
3. **Isolamento**: use `branch`/`share` para workers paralelos de edição e `inherit` para leitura/QA.

---

## 6. Agente Independente de QA & Loop de Verificação no SO Real
Separação obrigatória **Autor × Verificador** antes de qualquer `done` (quando `workflow.independent_qa: true`):
1. **Despacho Obrigatório:** invoque um 2º agente limpo via `invoke_subagent` com `TypeName: "self"`, `Role: "QA Independente"` e `Workspace: "inherit"`.
2. **Regra de Ouro (Somente Verificação):** o agente QA é **proibido** de editar código de produção em `lib/` ou mascarar testes; apenas executa verificações e reporta evidências.
3. **Execução Real no SO:**
   - **Nível 1 — Obrigatório (Host OS):** `.\.agents\scripts\verify.ps1` (Windows) ou `./.agents/scripts/verify.sh` (Linux/macOS) + `git diff --stat` contra Guardrails Negativos.
   - **Nível 2 — Condicional (`qa_device_check: auto | always`):** verifique `pubspec.yaml` antes de exigir `integration_test`/`patrol`; se não houver device/AVD conectado em modo `auto`, registre `"Nível 2 não executado: nenhum device/AVD conectado"`.
4. **Laudo Obrigatório (`### Laudo QA Independente`):** deve conter `Veredito: APROVADO | REPROVADO`, SO/ambiente/device, comandos com exit code, critérios de aceitação, violação de Guardrails Negativos e bloqueios (se reprovado).
5. **Loop de Retorno e Escalonamento:** em caso de `REPROVADO`, mova a task de `review` de volta para `red`/`green`, corrija e re-execute um novo `QA Independente`. Após **2 reprovações consecutivas**, pare o loop automático e escale ao usuário com o diagnóstico.
6. **Anti-Alucinação**: proibido declarar testes verdes ou execução em device sem execução real de ferramentas.

---

## 7. Governança & Isolamento Git
- **Specs & Board**: a governança única v4.1 usa `<specs_dir>/SPEC.md` + `<specs_dir>/board.json` (configurável em `.agents/harness.yaml`, padrão `_specs`). Arquivos legados de quadro em Markdown não devem receber novas tarefas.
- **Política de `.gitignore`**: `setup.ps1` e `init.sh` **não** alteram `.gitignore` automaticamente. Versionar `GEMINI.md` e `.agents/` ou ignorá-los localmente via `.gitignore` é decisão explícita do projeto consumidor.
