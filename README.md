# ⚡ Antigravity Harness

Harness de engenharia de software para o **Google Antigravity** (agnóstico de modelo, política `inherit`), com separação estrita de contextos entre **Flutter (Mobile)**, **React Native (Expo)** e **Web & Landing Pages**.

---

## 🧠 Papéis Agnósticos de Modelo (`inherit`)

O harness **não escolhe nem força modelos**: todos os papéis e subagentes herdam o modelo selecionado por você na IDE Antigravity (`Model: "inherit"`):

| Papel | Subagente (`c5`) | Responsabilidade Principal | Workflow / Ação |
|---|---|---|---|
| **Diretor Geral (CEO/CTO Virtual)** | `executive` | Visão, PRD, metas, memória e delegação ao squad | Dispara `plan.md`, delega ao `orchestrator` e aciona `harness-evolver` |
| **Arquiteto** | `architect` | Requisitos, modelagem de dados e contratos técnicos | Executa `core/workflows/plan.md` gerando `<specs_dir>/SPEC.md` |
| **Orquestrador** | `orchestrator` | Fila, WIP, ondas TDD, `board.json` e worktrees | Executa `core/workflows/orchestrate.md` (`TODO → PR_READY` / `BLOCKED_ESCALATION`) |
| **Frontend / Backend / Worker** | `frontend`, `backend`, `worker` | Execução isolada em Git Worktree (`squad/<card-id>`) | Lê no máx. 2 skills **sob demanda** de `.agents/skills_library/` |
| **QA Independente** | `qa-independent` | Verificação somente leitura no SO real (`worker != qa != reviewer`) | Roda `verify.{ps1,sh}` atrelado ao `commit_sha` e emite laudo |
| **Code Reviewer** | `reviewer` | Escopo, segurança, regressão e caça-testes falsos positivos | Emite `REVIEW_APPROVED` / `REVIEW_REJECTED` atrelado ao `commit_sha` |
| **Segurança (contínuo)** | `security` | Segredos, OWASP, injection/XSS e exposição de dados | Atua no PRD/SPEC e em `IN_VALIDATION` |
| **Memória (contínuo)** | `memory` | Consistência de `PROJECT_BRAIN`/`EXPERIENCE` e anti-alucinação | Valida evidências reais inter-ambientes |

---

## 🚀 Instalação Rápida em Qualquer Projeto

Execute o comando a partir da pasta raiz do seu projeto de destino:

### 0. Modo Interativo (Pergunta qual stack usar)
Ao iniciar um projeto novo sem passar `-Profile`, o instalador lista os perfis disponíveis (`flutter`, `react-native`, `web-sites`) e pergunta qual usar:

- **Windows (PowerShell)**:
  ```powershell
  & "caminho\para\antigravity-harness\setup.ps1"
  ```
- **Linux / macOS**:
  ```bash
  /caminho/para/antigravity-harness/init.sh
  ```

### 1. Projeto Flutter (Mobile / SQLite Offline-First)
Instala ou atualiza diretrizes, workflows, `harness-studio.html` e skills mobile (preservando `_specs/` e skills customizadas):

- **Windows (PowerShell)**:
  ```powershell
  # Em um projeto existente:
  & "caminho\para\antigravity-harness\setup.ps1" -Profile flutter
  # Para criar um app Flutter novo + estrutura Clean Architecture + MCPs opcionais:
  & "caminho\para\antigravity-harness\setup.ps1" -Profile flutter -InitApp -Org com.suaempresa -WithOptionalMcps
  ```
- **Linux / macOS**:
  ```bash
  # Em um projeto existente:
  /caminho/para/antigravity-harness/init.sh flutter
  # Para criar um app Flutter novo + pastas + MCPs opcionais:
  /caminho/para/antigravity-harness/init.sh flutter . --init-app --org com.suaempresa --with-optional-mcps
  ```

> **Auto-evolução:** Cada projeto instalado também recebe `.agents/PROJECT_BRAIN.md` (memória curada local), `.agents/HARNESS_FEEDBACK.md` e `.agents/experience/EXPERIENCE.template.md`.

### 2. Projeto React Native (Expo / TypeScript / NativeWind)
Instala diretrizes, workflows, `harness-studio.html` e 5 skills Expo (`rn-expo-architecture`, `rn-ui-nativewind`, `rn-state-data`, `rn-testing-qa`, `rn-release-eas`):

- **Windows (PowerShell)**:
  ```powershell
  & "caminho\para\antigravity-harness\setup.ps1" -Profile react-native
  ```
- **Linux / macOS**:
  ```bash
  /caminho/para/antigravity-harness/init.sh react-native
  ```

### 3. Projeto Web / Landing Pages (Next.js / Tailwind / SEO)
Instala apenas diretrizes, workflows e skills web:

- **Windows (PowerShell)**:
  ```powershell
  & "caminho\para\antigravity-harness\setup.ps1" -Profile web
  ```
- **Linux / macOS**:
  ```bash
  /caminho/para/antigravity-harness/init.sh web
  ```

---

## 📂 Estrutura Modular do Repositório

```text
antigravity-harness/
├── core/                                # Núcleo compartilhado independente de stack
│   ├── GEMINI.base.md                   # Protocolo base pt-BR, subagentes e verification gate
│   ├── skills/                          # antigravity-skill-orchestrator, spec-discovery, skill-creator, harness-evolver
│   ├── sub_agents/                      # c5: executive, architect, orchestrator, frontend, backend, worker, qa-independent, reviewer, security, memory
│   ├── templates/                       # board.json, runtime.json, PROJECT_BRAIN.md, HARNESS_FEEDBACK.md, EXPERIENCE.md, DESIGN_SYSTEM.md
│   └── workflows/                       # plan, orchestrate, auth-login, project-setup, ci-cd-pipeline
├── bridge/                              # Runtime bridge Python (zero deps) para upstream/harness2
│   ├── harness2_bridge.py               # validate | export | record-experience | run-demo
│   └── scripts/verify_harness.py        # c7: auditoria estrutural leve + hook Codex
├── scripts/                             # Sincronização do submodule upstream/harness2
│   ├── sync-upstream.ps1                # Windows / PowerShell 5.1+
│   └── sync-upstream.sh                 # Linux / macOS
├── upstream/
│   └── harness2/                        # Git Submodule oficial google-research/harness2 (nunca editar)
├── profiles/
│   ├── flutter/                         # Perfil Mobile & SaaS Offline-First
│   │   ├── profile.yaml                 # Manifesto de aliases, skills e MCPs (default/optional)
│   │   ├── GEMINI.flutter.md            # Clean Architecture, 4 estados, codegen, segurança e gates
│   │   └── skills/                      # 24 skills Dart/Flutter (arquitetura, Dio, codegen, goldens, observabilidade, etc.)
│   ├── react-native/                    # Perfil Mobile Expo / TypeScript / NativeWind
│   │   ├── profile.yaml                 # Aliases: rn, expo | mcps.default: []
│   │   ├── GEMINI.react-native.md       # Expo Router, Zod, TanStack Query, Zustand e EAS
│   │   └── skills/                      # 5 skills RN (arquitetura, UI NativeWind, estado/dados, testes, release EAS)
│   └── web-sites/                       # Perfil Web & Landing Pages
│       ├── profile.yaml                 # Manifesto do perfil Web
│       ├── GEMINI.web.md                # Next.js App Router, Tailwind, Core Web Vitals e SEO
│       └── skills/                      # web-performance-seo, web-landing-conversion, web-responsive-ui
├── .agents/scripts/                     # Gates de verificação (verify.ps1 e verify.sh) copiados no setup
├── harness-studio.html                  # Kanban visual (_specs/board.json) + leitor de SPEC.md
├── COMANDOS.md                          # Guia operacional do dia a dia (início/fim de sessão e prompts)
├── setup.ps1                            # Instalador/atualizador unificado para Windows
├── init.sh                              # Instalador/atualizador unificado para Unix/macOS
└── README.md
```

> 📘 **Guia prático do dia a dia:** consulte [COMANDOS.md](COMANDOS.md) (também copiado para `.agents/COMANDOS.md` em todo projeto instalado) para ver prompts prontos de início de sessão, ciclo SDD/TDD e encerramento/handoff.

---

## 🔄 Fluxo de Desenvolvimento no Antigravity

1. **Fase 1: Especificação (`architect`)**
   - Solicite: *"Execute o workflow plan.md para a funcionalidade [Nome]"*.
   - Gera `<specs_dir>/SPEC.md` com contratos, checklist e tarefas atômicas sem tocar no código de produção.

2. **Fase 2: Orquestração e Paralelismo (`orchestrator` + `worker`)**
   - Após aprovar o Stop Gate, solicite: *"Execute o workflow orchestrate.md para a SPEC.md aprovada"*.
   - Quebra a spec em ondas de dependência e despacha subagentes `worker` em paralelo via `invoke_subagent` (`Model: "inherit"`).

3. **Fase 3: Verification Gate Multi-Stack (`qa-independent`)**
   - Execute `.agents/scripts/verify.ps1` (Windows) ou `.agents/scripts/verify.sh` (Linux/macOS/CI), que detectam automaticamente a stack:
     - **Flutter (`pubspec.yaml`):** Design System Gate, `dart format`, `dart analyze`, `flutter test -j 1`.
     - **React Native (`package.json` com `expo`/`react-native`):** `tsc --noEmit`, `npm run lint`, `npm test -- --ci --watchAll=false`.
     - **Web (`package.json`):** `tsc --noEmit`, `npm run lint`, `npm run build` (+ `npm test` se configurado).
   - Tarefas só são concluídas após `Laudo QA Independente` aprovado e exit code 0.

---

## 🔗 Integração com Google Research Harness² (`upstream/harness2`)

Este repositório consome o **[google-research/harness2](https://github.com/google-research/harness2)** como Git Submodule em `upstream/harness2/` (mantido 100% limpo para receber atualizações contínuas). O `bridge/harness2_bridge.py` conecta nossos **8 componentes (`c1..c8`)**, **skills**, **subagentes** e **Experience Library** diretamente às APIs reais do upstream (incluindo compatibilidade com Windows via shims locais sem alterar o upstream):

```powershell
# 1. Atualizar o submodule para o topo do google-research/harness2 e revalidar
.\scripts\sync-upstream.ps1
# (Linux/macOS: ./scripts/sync-upstream.sh)

# 2. Validar todas as árvores (28 Flutter, 9 React Native, 7 Web, 4 subagentes, hooks, caps always-on)
py bridge/harness2_bridge.py validate --profile all --surface both --jinja-safe

# 3. Exportar um perfil para o formato nativo OpenCode ou Codex
py bridge/harness2_bridge.py export --profile react-native --surface opencode --output .harness2-export/rn --jinja-safe

# 4. Registrar uma lição estruturada na Experience Library (.agents/experience/)
py bridge/harness2_bridge.py record-experience `
  --library-root .agents/experience --domain flutter --task-id TASK-01 `
  --profile flutter --surface opencode `
  --cue "Quando..." --lesson "Fazer..." --evidence "Contraste observado..."

# 5. Executar o loop real Propose-Probe-Compose localmente (zero credenciais)
py bridge/harness2_bridge.py run-demo --profile flutter --output runs/h2-demo --k 1 --mode parallel
```

| Código | Componente Harness² | Caminho no `antigravity-harness` |
|---|---|---|
| `c1` | System Prompt | `core/GEMINI.base.md` |
| `c2` | Guardrails | `profiles/<stack>/GEMINI.<stack>.md` |
| `c3` | Memory | `.agents/PROJECT_BRAIN.md` + `.agents/experience/` (`EXPERIENCE.md` / `INDEX.md`) |
| `c4` | Tool Guidance | `.agents/mcp_config.json` (+ `.agents/mcp.json`) + `profiles/<stack>/profile.yaml` |
| `c5` | Subagents | `core/sub_agents/*/AGENT.md` |
| `c6` | Skills | `core/skills/` (4) + `profiles/flutter/skills/` (24) / `profiles/react-native/skills/` (5) / `profiles/web-sites/skills/` (3) |
| `c7` | Scripts | `.agents/scripts/verify.{ps1,sh}` + `bridge/scripts/verify_harness.py` |
| `c8` | Plugins / Hooks | `.codex/hooks.json` (gerado na superfície Codex) |
