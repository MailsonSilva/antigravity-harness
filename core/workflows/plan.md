# Workflow: Planejamento Arquitetural (`architect` / SPEC)

**Política de Modelo**: `inherit` (usa o modelo selecionado por você na IDE Antigravity).
**Gatilho**: **Automático por padrão** (`workflow.require_plan: true` em `.agents/harness.yaml`) para qualquer pedido que altere arquivos.
- **Ajuste pequeno/médio:** apresentar **Micro-Plano inline no chat** (perguntas/premissas, arquivos alvo, Guardrails Negativos, estratégia `RED → GREEN`, plano de QA Independente e pedido explícito de confirmação) sem exigir arquivo longo.
- **Feature nova / refatoração estrutural:** executar o fluxo completo abaixo com `spec-discovery`.

**Saída Obrigatória (feature/refatoração estrutural)**: Arquivo `<specs_dir>/SPEC.md` (ou arquivo numerado quando `specs_dir` for `docs/specs/`) validado e aprovado antes de qualquer escrita de código. A resolução de `<specs_dir>` deve seguir `workflow.specs_dir` em `.agents/harness.yaml`, com fallback em `workspaces.*.specs_dir` e padrão `_specs`.

---

## 1. Objetivo da Fase
Mapear integralmente os requisitos de negócio, contratos de dados, dependências e critérios de aceitação, eliminando ambiguidades sem consumir tokens em implementações precipitadas.

---

## 2. Etapas de Execução

### Passo 1: Inspeção Prévia do Contexto
- Ler `.agents/harness.yaml` (se existir) para identificar `workflow` (`stop_gate`, `require_plan`, `require_tasks`, `independent_qa`, `qa_device_check`, `specs_dir`), `workspaces`, `design_system_dirs` e `state_management`.
- Ler `.agents/PROJECT_BRAIN.md` (se existir) para respeitar invariantes ativas e padrões depreciados.
- Ler `.agents/experience/INDEX.md` (se existir) e PRD existente em `<specs_dir>/` (ex.: `PRD.md`, se houver) para reutilizar lições aprendidas e não contradizer requisitos já definidos.
- Verificar `_references/brand/DESIGN_SYSTEM.md` e **`_references/screens/`** (se a feature envolver UI):
  - Confirmar se `DESIGN_SYSTEM.md` já está preenchido ou ainda é template (`[Nome do App]`), e se há imagens/wireframes em `_references/screens/`.
  - Se ainda não houver direção visual fechada, incluir no Passo 2 a pergunta opcional sobre **estratégia visual & protótipo**: (a) basear-se em `_references/screens/`, (b) gerar protótipo rápido em HTML/SVG/wireframe, (c) conectar um MCP de design opcional (`Stitch`, `Figma` ou `Canva`) para criar/ler telas e tokens, ou (d) seguir direto com os tokens do `DESIGN_SYSTEM.md` (sem travar quem não usa MCP).
- Ler arquivos de configuração do projeto (`pubspec.yaml` ou `package.json`) para detectar a stack real (ex: `Provider`, `Riverpod`, `Bloc`, `Dio`, `http`, `sqflite`, `Supabase`, `integration_test`, `patrol`) sem assumir bibliotecas não declaradas.
- Inspecionar a estrutura existente de diretórios e contratos já estabelecidos.
- Identificar dependências de persistência (ex: SQLite local, Supabase, API REST, FTP).

### Passo 2: Entrevista e Alinhamento Técnico (Cirúrgico)
- Formular no máximo **3 a 5 perguntas diretas** sobre lacunas reais (incluindo definição de paleta/tipografia em `_references/brand/DESIGN_SYSTEM.md` caso ainda seja template, transições de estado, falhas offline/rede, contratos de erro e limites de escopo).
- Propor escolhas padrão para UX, modelos de erro e offline-first caso o usuário não especifique.

### Passo 3: Geração da `<specs_dir>/SPEC.md` (Micro-Spec)
Escrever uma **Micro-Spec** enxuta (uma fatia vertical por vez, legível em ~2 minutos) seguindo rigorosamente a estrutura abaixo:

```markdown
# SPEC: [Nome da Funcionalidade]

## 0. Pedido Refinado (Escopo Consolidado)
- Versão clara, enxuta e sem ambiguidade do pedido do usuário (3–5 linhas) após leitura do código, memória e PRD.

## 1. Visão Geral e Contexto de Negócio
- Descrição concisa do objetivo (fatia vertical única).
- Perfis de usuário impactados.

## 2. Contratos de Dados & Entidades
- Estrutura das entidades (tipos, campos obrigatórios, nulos).
- Migrações necessárias (se SQLite/Postgres) ou esquemas DTO.

## 3. Arquitetura e Camadas
- **Domain**: Entidades e interfaces de repositórios.
- **Data**: Implementações de data sources e mappers.
- **Presentation / UI**: Componentes, telas, gerenciamento de estado e 4 estados (`Loading`, `Empty`, `Error`, `Success`).

## 4. Guardrails Negativos (Fora de Escopo / Não Tocar)
- Arquivos, módulos e contratos existentes que NÃO devem ser alterados pelos subagentes.

## 5. Matriz de Tarefas Atômicas (TDD First → Para o Orquestrador)
Classifique cada tarefa com `Dificuldade` (`low` | `medium` | `high`) e `Prioridade` (`P1` | `P2` | `P3`):

| Status | ID | Tarefa | Dificuldade | Prioridade | Depende de |
|---|---|---|---|---|---|
| [ ] | `TASK-01` | [Base/Contratos] Entidades, interfaces e schemas | `low` | `P1` | — |
| [ ] | `TASK-02` | [Fase RED] Testes mapeados 1:1 dos critérios da Seção 6 | `medium` | `P1` | `TASK-01` |
| [ ] | `TASK-03` | [Fase GREEN] Implementação mínima para passar nos testes da `TASK-02` | `medium` | `P1` | `TASK-02` |
| [ ] | `TASK-04` | [QA Independente] Verificação real no SO por 2º agente limpo antes de `done` | `low` | `P1` | `TASK-03` |

## 6. Critérios de Aceitação (Dado / Quando / Então → Teste RED 1:1)
- Cenários principais de sucesso → `[arquivo_test.dart :: caso]`
- Cenários de borda (offline, erro de rede, dados vazios) → `[arquivo_test.dart :: caso]`

## 7. Comandos do Gate de Verificação
- Comando unificado: `[.\.agents\scripts\verify.ps1 | ./.agents/scripts/verify.sh]`
- Comando de lint: `[dart analyze | npm run lint]`
- Comando de testes: `[flutter test <arquivo> | npm test]`
```

### Passo 4: Stop Gate (Aprovação Humana & Escolha da Fila)
Apresentar o **Pedido Refinado** + resumo executivo da `<specs_dir>/SPEC.md` com a tabela `TASK-01..N | Dificuldade | Prioridade | Depende de` e perguntar explicitamente ao usuário:
- *"Aprova executar todas as tarefas na ordem, ou prefere escolher por quais começar (ex.: apenas `TASK-01` ou priorizar `low`/`high`)?"*
Aguardar aprovação explícita antes de criar tasks em `board.json` ou invocar `orchestrate.md`.

### Passo 5: Auto-Revisão Pós-PRD (`harness-evolver`)
Imediatamente após a aprovação do PRD/SPEC (gatilho `post_prd`), acionar `harness-evolver` (junto ao módulo `memory`) para verificar se surgiram novas regras de domínio, lacunas recorrentes ou riscos de segurança que devam ser registrados em `.agents/PROJECT_BRAIN.md`, `.agents/HARNESS_FEEDBACK.md` ou na skill correspondente.
