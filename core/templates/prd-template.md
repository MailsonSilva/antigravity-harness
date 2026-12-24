---
project_name: "NomeDoProjeto"
version: "0.1.0"
date: "YYYY-MM-DD"
status: "draft" # draft | approved | in_progress | completed

# Plataforma(s) / alvos do produto (definidos na concepção)
platforms:
  android: false
  ios: false
  web: false
  api_backend: false

# Decisões tecnológicas abertas (preenchidas antes do código)
technology_choices:
  stack: "to_be_decided"             # ex: flutter, react-native-expo, nextjs, api-rest
  persistence_type: "to_be_decided"  # ex: local_first, cloud_only, hybrid_sync, serverless, none
  primary_database: "to_be_decided"  # ex: sqlite, drift, postgres, supabase, firebase, none
  auth_strategy: "to_be_decided"     # ex: oauth, jwt, local_pin, session, none
  storage_strategy: "to_be_decided"  # ex: local_device, s3_r2, supabase_storage, none
  styling_approach: "design_tokens"  # design_tokens, tailwind, nativewind, material3
---

# PRD: {{project_name}}

## 1. Visão Geral, Público-Alvo e Métricas
- **Problema Central**: Qual dor real o produto resolve e quem sofre com ela hoje?
- **Proposta de Valor / Solução**: O que entrega com o menor atrito possível?
- **Público-Alvo e Persona (ICP)**: Perfil, contexto de uso e nível técnico de quem vai usar/pagar.
- **Métrica de Sucesso (North Star Metric)**: Número mensurável que valida o produto (ex.: ativação, retenção, tempo economizado, conversão).
- **Fora de Escopo (Guardrails Negativos do Produto)**: O que **não** será feito nesta versão.

---

## 2. Definição e Justificativa de Tecnologias (Tech Stack)
- **Stack principal** (`flutter` / `react-native` / `web-sites` / `backend`): *Decisão + justificativa curta.*
- **Persistência de Dados**: *Decisão (ex.: local-first SQLite vs. nuvem) + justificativa.*
- **Autenticação e Sessão**: *Decisão + requisitos de segurança.*
- **Armazenamento de Arquivos/Imagens**: *Decisão ou N/A.*
- **Ambientes / Flavors**: *`dev`, `staging`, `prod` e estratégia de segredos.*

---

## 3. Escopo de Plataformas & Restrições Não-Funcionais
- **Plataformas-alvo e versões mínimas**: [Android / iOS / Web / Desktop / API]
- **Capacidades críticas**: [offline-first, notificações, câmera, biometria, SEO/SSR, etc.]
- **Performance / Acessibilidade**: [ex.: 60fps mobile, Core Web Vitals, WCAG AA, alvos de toque 44–48dp]
- **Matriz de dispositivos / breakpoints prioritários**: [ex.: mobile 360px+, tablet, desktop 1280px+]

---

## 4. Identidade Visual, Referências & Protótipo (Opcional se sem UI)
- **Design System (SSOT Visual)**: `_references/brand/DESIGN_SYSTEM.md` (cores semânticas Light/Dark, tipografia, espaçamentos, raios e componentes).
- **Modelos de Tela / Referências Locais**: coloque prints, wireframes ou exportações em **`_references/screens/`**.
- **Estratégia de Protótipo escolhida** *(marcar uma ou combinar)*:
  - [ ] Seguir referências locais em `_references/screens/`
  - [ ] Gerar protótipo rápido em HTML/SVG/wireframe antes de codar a UI
  - [ ] Conectar MCP de design opcional (`Stitch`, `Figma`, `Canva` ou equivalente) para criar/extrair telas e tokens
  - [ ] Seguir direto com os tokens de `_references/brand/DESIGN_SYSTEM.md`
- **Paleta Preliminar & Tipografia**:
  - Primária: `#XXXXXX` | Secundária: `#XXXXXX` | Superfície: `#XXXXXX`
  - Tipografia: [Inter, Roboto, etc.]

---

## 5. Jornadas do Usuário e Épicos

### Épico 1: [Nome do Fluxo Principal]
- **Como** [persona / público-alvo],
- **Quero** [ação no produto],
- **Para** [benefício mensurável].

**Critérios de Aceitação Obrigatórios (quando houver UI):**
- [ ] `Success` (caminho feliz).
- [ ] `Loading` (skeleton ou feedback não intrusivo).
- [ ] `Empty` (mensagem clara + CTA de ação rápida).
- [ ] `Error` (mensagem em pt-BR + botão de retentativa).

---

## 6. Diagrama Conceitual de Arquitetura
*Fluxo de dados autocontido (Mermaid ou HTML/SVG):*

```mermaid
flowchart LR
  UI["UI / Entrada"] --> State["Estado / Controlador"]
  State --> Domain["Domain / Casos de Uso"]
  Domain --> Repo["Repositório / API"]
  Repo --> Data["Banco Local / Cloud"]
```

---

## 7. Próximo Passo (Fatiamento Técnico)
- Aprovar este PRD no **Stop Gate** (dispara gatilho `post_prd` do `harness-evolver`).
- Fatiar o primeiro épico em uma Micro-Spec enxuta (`<specs_dir>/SPEC.md`) via `.agents/workflows/plan.md`.
