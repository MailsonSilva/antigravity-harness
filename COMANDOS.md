# 📘 Guia Operacional — Antigravity Harness v5

Referência rápida para uso no dia a dia: Esteira AI Squad (`executive`, `architect`, `orchestrator`, `frontend`, `backend`, `worker`, `qa-independent`, `reviewer`, `security`, `memory`), biblioteca de skills sob demanda (`.agents/skills_library/`), workflows repetitivos (`auth-login`, `project-setup`, `ci-cd-pipeline`), gatilhos de auto-evolução (`post_prd` / `post_pr_ready`), Kanban Studio e Harness².

> **Novidade v4.1:** **Stop Gate, Micro-Plano, criação de Tasks (`TASK-XX` em `<specs_dir>/board.json` + checklist vivo) e QA Independente no SO real já são automáticos** — você não precisa mais colar prompts longos só para acioná-los.
> - **Bypass explícito:** para ajustes mecânicos/triviais (typo, formatação, rename isolado), diga explicitamente no prompt *"pode fazer direto"* para pular o Stop Gate.
> - **Configuração em `.agents/harness.yaml` (`workflow:`):** `stop_gate` (`always` | `medium_and_large` | `off`), `require_plan`, `require_tasks`, `independent_qa`, `qa_device_check` (`auto` | `always` | `never`) e `specs_dir` (`_specs` ou `docs/specs`).

---

## 1. Comandos de Terminal (Setup, Novo App & Atualização)

### Criar um app Flutter novo do zero (`-InitApp`)
Cria o projeto via `flutter create`, gera a árvore Clean Architecture (`lib/core/*`, `lib/features/`, `test/`, `integration_test/`, `_references/`) e instala `GEMINI.md`, `.agents/`, `_specs/board.json` e `harness-studio.html`:

- **Windows (PowerShell):**
  ```powershell
  & "C:\caminho\para\antigravity-harness\setup.ps1" -Profile flutter -InitApp -Org com.suaempresa -TargetDir "C:\caminho\do\novo_app"
  ```
- **Linux / macOS / WSL:**
  ```bash
  /caminho/para/antigravity-harness/init.sh flutter /caminho/do/novo_app --init-app --org com.suaempresa
  ```

### Instalar ou atualizar em um projeto existente
Preserva `_specs/`, `.agents/PROJECT_BRAIN.md`, `.agents/HARNESS_FEEDBACK.md` e skills customizadas; atualiza apenas arquivos gerenciados (com backup em `%TEMP%`/`/tmp`):

```powershell
# Windows (a partir da raiz do projeto)
& "C:\caminho\para\antigravity-harness\setup.ps1" -Profile flutter
```
```bash
# Linux / macOS
/caminho/para/antigravity-harness/init.sh flutter .
```

### Quality Gate Unificado Multi-Stack (`verify.ps1` / `verify.sh`)
Todo projeto instalado recebe `.agents/scripts/verify.ps1` (Windows) e `.agents/scripts/verify.sh` (Linux/macOS/CI), que detectam automaticamente a stack:
- **Flutter (`pubspec.yaml`):** Design System Gate (`design_system_dirs` / `design_system_ignore`), `dart format --output=none --set-exit-if-changed .`, `dart analyze` e `flutter test -j 1`.
- **React Native (`package.json` com `expo`/`react-native`):** `npx tsc --noEmit`, `npm run lint` e `npm test -- --ci --watchAll=false`.
- **Web / Node (`package.json`):** `npx tsc --noEmit`, `npm run lint` e `npm run build` (+ `npm test` se configurado).
```powershell
# Windows
.\.agents\scripts\verify.ps1
```
```bash
# Linux / macOS / GitHub Actions
./.agents/scripts/verify.sh
```

### Topologia e Isolamento Git (`.agents/harness.yaml` e `.gitignore`)
- `.agents/harness.yaml` é gerado e sincronizado automaticamente (`version`, `profile`, `mcp_servers`, `skills`), preservando customizações em `workflow` (`stop_gate`, `require_plan`, `require_tasks`, `independent_qa`, `qa_device_check`, `specs_dir`) e `workspaces` (`design_system_dirs`, `design_system_ignore`, `specs_dir`, `state_management`).
- Se um projeto legado ainda possuir `_specs/task-board.md`, o instalador **não** apaga o histórico, mas avisa que ele é legado em favor de `_specs/board.json` (recomenda-se arquivar o arquivo antigo).
- Os instaladores garantem apenas `.worktrees/` no `.gitignore` (para isolar Git Worktrees da Esteira AI Squad) sem alterar demais regras; decida no projeto-alvo se `GEMINI.md` e `.agents/` serão versionados ou ignorados.

### Esteira AI Squad v5 (Worktrees, `runtime.json`, `skills_library` e Auto-Evolução)
- **Skills sob demanda:** apenas as 4 skills core ficam em `.agents/skills/`; as skills de stack (`24` Flutter, `5` RN, `3` Web) ficam em `.agents/skills_library/` e são lidas sob demanda (`máx. 2`) por `frontend`, `backend` e `worker`.
- **Workflows de alta repetição:** `.agents/workflows/auth-login.md`, `project-setup.md` e `ci-cd-pipeline.md`.
- **Auto-evolução:** gatilhos `post_prd` e `post_pr_ready` em `.agents/runtime.json` acionam `harness-evolver`.
- **Configuração de runtime:** `.agents/runtime.json` (copiado de `core/templates/runtime.json` sem sobrescrever se já existir) define `max_concurrent_agents: 10`, `wip_limits`, `max_consecutive_rejections: 5`, `worktree_root: ".worktrees"` e `roles` (todos os 10 papéis com `"model": "inherit"`).
- **Regras de ouro:** `worker != qa-independent != reviewer`; novo `commit_sha` invalida `qa_status` e `review_status`; `retry_count >= 5` move o card para `BLOCKED_ESCALATION`; merge/deploy ficam fora da esteira (encerra em `PR_READY`).
- **Gerenciamento de Git Worktrees (`1 card = 1 branch = 1 worktree`):**
```powershell
# Windows (PowerShell)
.\.agents\scripts\worktree.ps1 create CARD-01
.\.agents\scripts\worktree.ps1 status CARD-01
.\.agents\scripts\worktree.ps1 remove CARD-01
```
```bash
# Linux / macOS / WSL
./.agents/scripts/worktree.sh create CARD-01
./.agents/scripts/worktree.sh status CARD-01
./.agents/scripts/worktree.sh remove CARD-01
```

### Flags úteis
- **Pular verificação de formatação (`dart format`)** em projetos legados em migração:
  - PowerShell: `.\.agents\scripts\verify.ps1 -SkipFormat` | Bash: `./.agents/scripts/verify.sh --skip-format`
- **Ativar MCPs opcionais** (`supabase_mcp`, `google_stitch`, `patrol_mcp`, `graft_ast`, `ai_memory`):
  - PowerShell: `-WithOptionalMcps` | Bash: `--with-optional-mcps`
- **Monorepo (subpasta do app Flutter):**
  - PowerShell: `-AppDir apps/mobile` | Bash: `--app-dir apps/mobile`
- **Perfil Web / Landing Pages:**
  - PowerShell: `-Profile web` | Bash: `./init.sh web .`

---

## 2. Como Iniciar uma Sessão de Trabalho (Boot de Contexto)

Copie e cole no chat ao abrir o projeto no dia seguinte para retomar exatamente de onde parou, sem desperdiçar janela de contexto:

```text
/antigravity-skill-orchestrator Leia .agents/PROJECT_BRAIN.md, _specs/board.json e _specs/SPEC.md (se existir). Me dê um resumo curto do estado atual, invariantes ativas e qual o próximo passo recomendado antes de editar qualquer arquivo.
```

---

## 3. Prompts do Ciclo Diário (SDD + TDD em Ondas)

### Passo 1 — Descoberta & Micro-Spec (`architect`)
Para toda nova funcionalidade ou refatoração média/grande:
```text
Execute .agents/workflows/plan.md usando spec-discovery para a funcionalidade: [Descreva a feature]. Faça as perguntas cirúrgicas necessárias antes de gerar _specs/SPEC.md.
```
*Após revisar e aprovar `_specs/SPEC.md`, avance para o Passo 2.*

### Passo 2 — Execução TDD em Ondas (`orchestrator` + `worker` + `qa-independent` + `reviewer`)
Roda na máquina de estados **`TODO → REFINING → IN_DEV → DEV_READY → IN_VALIDATION → PR_READY`** (ou **`BLOCKED_ESCALATION`** em 5 reprovações consecutivas), com worktree isolada por card, invalidação por `commit_sha` e `Model: "inherit"`:
```text
Execute .agents/workflows/orchestrate.md para _specs/SPEC.md aprovada. Respeite os Guardrails Negativos e atualize _specs/board.json a cada onda.
```

### Passo 3 — Tarefas Rápidas, Bugfixes ou Refatorações Pontuais
Para correções ou ajustes menores que não exigem `SPEC.md` completa:
```text
/antigravity-skill-orchestrator Preciso [corrigir bug X / criar widget Y / ajustar query Z]. Faça a triagem e delegue apenas com as skills necessárias, validando com flutter test e dart analyze no final.
```

### Passo 4 — Auditoria de Arquitetura (`egm-*`)
Quando quiser uma revisão crítica profunda do projeto ou de um plano:
- **Mapear realidade vs. docs:** *"Rode `egm-codebase-details` para confrontar a documentação com o código real."*
- **Simplificar / cortar excessos:** *"Rode `egm-zoom-out` e `egm-design` em paralelo para revisar nossa arquitetura."*
- **Validar plano antes de codar:** *"Rode `egm-implementation-readiness` na `_specs/SPEC.md`."*

---

## 4. Usando o `harness-studio.html` (Kanban & Visualizador de SPEC)

1. Abra `harness-studio.html` no **Chrome** ou **Edge**.
2. Clique em **📁 Conectar Pasta do Projeto** e selecione a raiz do seu app.
3. Acompanhe os cards em `_specs/board.json` (`Backlog`, `Fase RED`, `Fase GREEN`, `Gate de Aprovação / review`, `Concluído`).
   - Cada card pode exibir `owner`, `qaStatus` (`pending` / `approved` / `rejected`) e `qaEvidence` (ex.: comando + exit code), mantendo compatibilidade total com boards antigos (`schemaVersion: 1`).
4. Clique em um card em **Gate de Aprovação (`review`)** para inspecionar o **Laudo QA Independente** (`APROVADO` | `REPROVADO`), ou **Aprovar** / **Reprovar** (com feedback direto para a IA voltar à fase `RED`).
5. Use a aba **📄 SPEC.md (Leitura)** na barra superior para consultar a especificação atual durante a revisão.

> O Studio usa trava otimista (`lastModified`) para nunca sobrescrever alterações feitas por subagentes no disco.

---

## 5. Como Encerrar uma Sessão de Trabalho (Handoff & Auto-Evolução)

Ao finalizar o expediente ou concluir uma entrega, use este prompt para preservar o estado para a próxima sessão:

```text
Vamos encerrar a sessão:
1. Atualize o bloco "Último Handoff & Decisões Recentes" em .agents/PROJECT_BRAIN.md (substituindo itens antigos, mantendo o arquivo enxuto).
2. Confirme que _specs/board.json e o checklist de _specs/SPEC.md refletem o estado real dos testes.
3. Se houve retrabalho ou lacuna em alguma skill/workflow hoje, registre uma sugestão (Status: pendente) em .agents/HARNESS_FEEDBACK.md.
4. Rode flutter analyze e flutter test para garantir tudo verde e faça um commit semântico em pt-BR.
```

---

## 6. Como Promover Melhorias de Volta para o `antigravity-harness`

Quando abrir o repositório `antigravity-harness` para evoluir o próprio harness, aponte o arquivo de feedback do app onde você trabalhou:

```text
Leia C:\caminho\do\meu_app\.agents\HARNESS_FEEDBACK.md, analise as entradas pendentes e proponha as melhorias aplicáveis nas skills/workflows oficiais do antigravity-harness.
```

---

## 7. Atualização e Runtime do Google Research Harness² (`upstream/harness2`)

```powershell
# Atualizar submodule upstream/harness2 e revalidar todos os perfis/superfícies
.\scripts\sync-upstream.ps1

# Validar árvores c1..c8 (OpenCode 24k / Codex 8k + Jinja-safe)
py bridge/harness2_bridge.py validate --profile all --surface both --jinja-safe

# Registrar lição na Experience Library (Harnessing-Level Recursion)
py bridge/harness2_bridge.py record-experience `
  --library-root .agents/experience --domain flutter --task-id TASK-XX `
  --profile flutter --surface opencode `
  --cue "Situação observada" --lesson "Regra acionável" --evidence "Contraste comportamental"

# Exercitar o loop real Propose-Probe-Compose localmente (sem credenciais)
py bridge/harness2_bridge.py run-demo --profile flutter --output runs/h2-demo --k 1 --mode parallel
```

No Linux/macOS, use `./scripts/sync-upstream.sh` e `python3` no lugar de `py`.
