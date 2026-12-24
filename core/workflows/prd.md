# Workflow: Concepção de Produto & PRD (`executive` / Discovery)

**Política de Modelo**: `inherit` (usa o modelo selecionado pelo usuário na IDE/CLI).
**Gatilho**: Início de produto novo, módulo grande ou mudança estratégica de escopo (antes de fatiar features em `plan.md`).
**Saída Obrigatória**: `<specs_dir>/PRD.md` (baseado em `<specs_dir>/PRD.template.md`), aprovado explicitamente pelo usuário no **Stop Gate** antes de criar `SPEC.md` ou editar código.

---

## 1. Etapas de Descoberta (Conversa Primeiro)

### Passo 1: Contexto Inicial
- Ler `.agents/PROJECT_BRAIN.md`, `.agents/harness.yaml` e `.agents/experience/INDEX.md` (se existirem).
- Conferir se já existem referências visuais em **`_references/screens/`** e se **`_references/brand/DESIGN_SYSTEM.md`** ainda está como template (`[Nome do App]`).

### Passo 2: Entrevista de Produto (Máx. 5 perguntas diretas por rodada)
1. **Problema & Público-Alvo (ICP):** qual dor resolve, quem usa/paga e qual métrica define sucesso (*North Star Metric*)?
2. **Escopo & Fora de Escopo:** quais são os 1–3 fluxos essenciais do MVP e o que **fica de fora** nesta versão?
3. **Tecnologias & Restrições:** qual stack (`flutter`, `react-native`, `web-sites`, `backend`), persistência (`local-first` vs cloud), autenticação, armazenamento e plataformas-alvo?
4. **Identidade Visual, Protótipo & MCP de Design (quando houver UI):**
   - Informar que modelos/prints podem ser colocados em **`_references/screens/`**.
   - Perguntar como prefere conduzir o visual (sem travar quem não usa MCP):
     - (a) Basear-se nas imagens em `_references/screens/`;
     - (b) Gerar um protótipo rápido (HTML/SVG/wireframe) antes de codar a UI;
     - (c) Conectar um MCP de design opcional (ex.: **Stitch**, **Figma** ou **Canva**) para criar/ler telas e tokens;
     - (d) Seguir direto preenchendo os tokens em `_references/brand/DESIGN_SYSTEM.md`.

### Passo 3: Gerar `<specs_dir>/PRD.md`
Preencher `<specs_dir>/PRD.md` seguindo `<specs_dir>/PRD.template.md` (incluindo diagrama Mermaid simples da arquitetura).

### Passo 4: Stop Gate (Aprovação Humana)
Apresentar resumo executivo do PRD (público-alvo, stack, épicos, estratégia visual/protótipo e fora de escopo) e **aguardar aprovação explícita**.

### Passo 5: Auto-Revisão Pós-PRD & Transição
- Após aprovação, acionar `harness-evolver` (gatilho `post_prd`) para registrar invariantes/regras em `.agents/PROJECT_BRAIN.md` ou `.agents/HARNESS_FEEDBACK.md`.
- Se houver UI e `DESIGN_SYSTEM.md` ainda for template, consolidar os tokens antes de iniciar a implementação visual.
- Encaminhar o **Épico 1** para `.agents/workflows/plan.md` (que gera `<specs_dir>/SPEC.md` com `TASK-01..N` classificadas por dificuldade e prioridade).
