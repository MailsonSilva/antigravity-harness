---
name: spec-discovery
description: Descoberta técnica estruturada (SDD) em formato de Micro-Spec com entrevista cirúrgica, guardrails negativos e mapeamento 1:1 de critérios de aceitação para testes RED.
category: Arquitetura & Produto
---

# Skill: Spec-Driven Discovery & Micro-Spec Contract

## 1. Princípio da Micro-Spec vs Micro-Plano
- **Ajuste pequeno/médio:** use o **Micro-Plano inline** no chat (perguntas/premissas, arquivos alvo, Guardrails Negativos, estratégia `RED → GREEN`, plano de QA Independente e pedido de confirmação).
- **Feature nova / refatoração estrutural:** cubra **uma fatia vertical** (legível em ~2 minutos) e salve em `<specs_dir>/SPEC.md` (ou arquivo numerado se `specs_dir` for `docs/specs/`, configurado em `workflow.specs_dir` no `.agents/harness.yaml`, padrão `_specs`).
- Evite PRDs monolíticos: se houver mais de 5–7 tarefas atômicas, divida em incrementos menores.

## 2. Contexto Prévio, Entrevista Cirúrgica & Design System Pré-Spec
Antes de fechar `<specs_dir>/SPEC.md` ou planejar telas:
1. **Leitura de Contexto:** consulte `.agents/PROJECT_BRAIN.md`, `.agents/experience/INDEX.md` e PRD existente em `<specs_dir>/` (quando presentes) para evitar contradições e repetir aprendizados já registrados.
2. **Verificação Visual, Protótipo & MCPs de Design (opcional se sem UI)**:
   - Confira se `_references/brand/DESIGN_SYSTEM.md` já está preenchido (ou ainda está como template `[Nome do App]`) e se existem modelos/prints em **`_references/screens/`**.
   - Se não houver referência visual fechada para uma tela nova, pergunte de forma rápida e não bloqueante se o usuário prefere: (a) usar imagens que ele colocar em `_references/screens/`, (b) gerar um protótipo rápido em HTML/SVG/wireframe antes de codar a UI, (c) conectar um MCP de design opcional (`Stitch`, `Figma` ou `Canva`) para criar/ler telas e tokens, ou (d) seguir direto com os tokens do `DESIGN_SYSTEM.md`.
3. Formule até **3 a 5 perguntas diretas** apenas para eliminar lacunas reais que não devem ser chutadas:
   - Transições de estado e comportamento offline/erro.
   - Contratos de dados, nulabilidade e regras de negócio/cálculo.
   - Limites de escopo (o que **não** deve ser alterado nesta entrega).

## 3. Estrutura Obrigatória de `<specs_dir>/SPEC.md`
1. **Pedido Refinado (Escopo Consolidado)**: 3–5 linhas reescrevendo o pedido do usuário de forma clara e sem ambiguidades.
2. **Contexto e Problema Real**: O que está quebrado, lento ou faltando.
3. **Contratos de Domínio, Dados e 4 Estados Visuais**: Entidades, tipos, fórmulas explícitas e comportamento da UI em `Loading`, `Empty`, `Error` e `Success`.
4. **Guardrails Negativos (Fora de Escopo / Não Tocar)**: Lista explícita de arquivos, módulos, rotas ou contratos existentes que os subagentes estão proibidos de alterar.
5. **Matriz de Tarefas Atômicas (`TASK-01..N`)**: com `Dificuldade` (`low` | `medium` | `high`), `Prioridade` (`P1` | `P2` | `P3`) e dependências, permitindo ao usuário escolher no Stop Gate se executa todas na ordem ou seleciona por qual começar.
6. **Cenários de Aceitação (Dado / Quando / Então) → Testes RED (1:1)**: Cada cenário deve indicar explicitamente qual arquivo/caso de teste (`unit`, `widget` ou `integration_test`/`patrol`, somente se presente no `pubspec.yaml`) provará o comportamento **antes** da implementação.
