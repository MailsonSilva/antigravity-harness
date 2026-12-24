# ⚡ Antigravity Harness (v5 — Agnóstico de Modelo & IDE)

Harness de engenharia de software modular, **100% agnóstico de modelo e de ferramenta** (política `inherit`, sem modelo padrão), com separação estrita de contextos entre **Flutter (Mobile)**, **React Native (Expo)** e **Web & Landing Pages**. Funciona com qualquer LLM/IDE/CLI (basta escolher o nome do arquivo de entrada com `-EntryFile`/`--entry-file`, padrão aberto `AGENTS.md`).

---

## 🧠 Papéis Agnósticos de Modelo (`inherit`)

O harness **não escolhe nem força modelos ou fornecedores**: todos os papéis e subagentes herdam o modelo selecionado por você na sua IDE/CLI (`inherit`):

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
│   ├── AGENTS.base.md                   # Protocolo base pt-BR, Stop Gate, subagentes e verification gate
│   ├── scripts/                         # Gates de verificação e worktrees (verify.{ps1,sh}, worktree.{ps1,sh})
│   ├── skills/                          # antigravity-skill-orchestrator, spec-discovery, skill-creator, harness-evolver
│   ├── sub_agents/                      # c5: executive, architect, orchestrator, frontend, backend, worker, qa-independent, reviewer, security, memory
│   ├── templates/                       # board.json, runtime.json, PROJECT_BRAIN.md, HARNESS_FEEDBACK.md, EXPERIENCE.md, DESIGN_SYSTEM.md, prd-template.md
│   └── workflows/                       # plan, orchestrate, auth-login, project-setup, ci-cd-pipeline
├── profiles/
│   ├── flutter/                         # Perfil Mobile & SaaS Offline-First
│   │   ├── profile.yaml                 # Manifesto de aliases, skills e MCPs (rules_file: PROFILE.md)
│   │   ├── PROFILE.md                   # Clean Architecture, 4 estados, codegen, segurança e gates
│   │   └── skills/                      # 24 skills Dart/Flutter
│   ├── react-native/                    # Perfil Mobile Expo / TypeScript / NativeWind
│   │   ├── profile.yaml                 # Aliases: rn, expo | mcps.default: []
│   │   ├── PROFILE.md                   # Expo Router, Zod, TanStack Query, Zustand e EAS
│   │   └── skills/                      # 5 skills RN
│   └── web-sites/                       # Perfil Web & Landing Pages
│       ├── profile.yaml                 # Manifesto do perfil Web
│       ├── PROFILE.md                   # Next.js App Router, Tailwind, Core Web Vitals e SEO
│       └── skills/                      # 3 skills Web
├── docs/                                # Documentação de referência do harness
├── tests/                               # Contratos automatizados (Pester + Bash)
├── harness-studio.html                  # Kanban visual (_specs/board.json) + leitor de SPEC.md
├── COMANDOS.md                          # Guia operacional do dia a dia
├── setup.ps1                            # Instalador/atualizador para Windows (-EntryFile AGENTS.md)
├── init.sh                              # Instalador/atualizador para Unix/macOS (--entry-file AGENTS.md)
└── README.md
```

> **Arquivo de entrada configurável:** por padrão, `setup.ps1` e `init.sh` geram `AGENTS.md` na raiz do projeto-alvo. Para ferramentas que esperam outro nome, passe `-EntryFile CLAUDE.md`, `-EntryFile GEMINI.md` (ou `--entry-file ...` no Bash).

> 📘 **Guia prático do dia a dia:** consulte [COMANDOS.md](COMANDOS.md) (também copiado para `.agents/COMANDOS.md` em todo projeto instalado) para ver prompts prontos de início de sessão, ciclo SDD/TDD e encerramento/handoff.

---

## 🔄 Fluxo de Desenvolvimento no Antigravity

1. **Fase 1: Especificação (`architect`)**
   - Solicite: *"Execute o workflow plan.md para a funcionalidade [Nome]"*.
   - Gera `<specs_dir>/SPEC.md` com contratos, checklist e tarefas atômicas sem tocar no código de produção.

2. **Fase 2: Orquestração e Paralelismo (`orchestrator` + `worker`)**
   - Após aprovar o Stop Gate, solicite: *"Execute o workflow orchestrate.md para a SPEC.md aprovada"*.
   - Quebra a spec em ondas de dependência e despacha subagentes `worker` em paralelo (recurso nativo da sua IDE/CLI, sempre herdando o modelo ativo).

3. **Fase 3: Verification Gate Multi-Stack (`qa-independent`)**
   - Execute `.agents/scripts/verify.ps1` (Windows) ou `.agents/scripts/verify.sh` (Linux/macOS/CI), que detectam automaticamente a stack:
     - **Flutter (`pubspec.yaml`):** Design System Gate, `dart format`, `dart analyze`, `flutter test -j 1`.
     - **React Native (`package.json` com `expo`/`react-native`):** `tsc --noEmit`, `npm run lint`, `npm test -- --ci --watchAll=false`.
     - **Web (`package.json`):** `tsc --noEmit`, `npm run lint`, `npm run build` (+ `npm test` se configurado).
   - Tarefas só são concluídas após `Laudo QA Independente` aprovado e exit code 0.

---

## 🧩 Mapa dos 8 Componentes (`c1..c8`)

| Código | Componente | Caminho no `antigravity-harness` |
|---|---|---|
| `c1` | System Prompt | `core/AGENTS.base.md` |
| `c2` | Guardrails | `profiles/<stack>/PROFILE.md` |
| `c3` | Memory | `.agents/PROJECT_BRAIN.md` + `.agents/experience/` (`EXPERIENCE.md` / `INDEX.md`) |
| `c4` | Tool Guidance | `.agents/mcp_config.json` (+ `.agents/mcp.json`) + `profiles/<stack>/profile.yaml` |
| `c5` | Subagents | `core/sub_agents/*/AGENT.md` |
| `c6` | Skills | `core/skills/` (4) + `profiles/flutter/skills/` (24) / `profiles/react-native/skills/` (5) / `profiles/web-sites/skills/` (3) |
| `c7` | Scripts | `core/scripts/{verify,worktree}.{ps1,sh}` (copiados para `.agents/scripts/` no setup) |
| `c8` | Hooks / Políticas | Gatilhos e workflows em `core/workflows/` |

## ✅ Validação do Repositório-Fonte

```powershell
# Windows (PowerShell 5.1+) — sem dependência de Python
Invoke-Pester .\tests\

# Linux / macOS / Git Bash
bash ./tests/verify_gate_contract.sh
```
