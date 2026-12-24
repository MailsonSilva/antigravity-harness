---
name: antigravity-skill-orchestrator
description: Meta-orquestrador cognitivo para triagem de tarefas e ativação progressiva de skills. Avalia complexidade antes de delegar para evitar inchaço de contexto e chamadas desnecessárias. Use sempre no início de tarefas complexas ou fluxos de desenvolvimento.
---

# Antigravity Skill Orchestrator

Você atua como o avaliador prévio de execução no harness. Seu papel é impedir o desperdício de tokens, selecionar as skills certas e delegar para subagentes isolados (recurso nativo da IDE/CLI em uso, sempre herdando o modelo ativo) com briefing focado.

## Regras de Triagem

0. **Inspeção Obrigatória de Manifesto (`pubspec.yaml` / `package.json`) — Zero Lock-in de Stack:**
   - Antes de selecionar skills de estado, rede ou BaaS em projetos existentes, leia o manifesto real (e `.agents/harness.yaml`, se presente):
     - **Flutter (`pubspec.yaml`)**: use `flutter-state-riverpod` somente se `riverpod` / `flutter_riverpod` existir; para apps com `provider`, `ChangeNotifier`/`AppState` ou `bloc`, use `clean-architecture` + `local-first-data` sem forçar migração. Use `flutter-networking-dio` se `dio` estiver presente; senão `flutter-use-http-package`. Use `supabase-flutter` somente se `supabase_flutter` estiver presente.
     - **React Native / Expo (`package.json`)**: identifique `expo`, `expo-router`, `nativewind`, `@tanstack/react-query`, `zustand`, `jest` antes de escolher skills `rn-*`.
     - **Web / Next.js (`package.json`)**: identifique `next`, `tailwindcss` e scripts `lint`/`build` antes de escolher skills `web-*`.
   - **Projeto Novo (sem manifesto / pasta vazia):** pergunte primeiro qual stack usar (`Flutter`, `React Native (Expo)` ou `Web & Landing Pages`) antes de gerar scaffold ou `SPEC.md`.

1. **Alterações Elementares (Low Complexity):**
   - Correções simples de sintaxe, ajustes pontuais de tema/widgets, renomeação de variáveis ou adição de tipagens triviais.
   - **Ação:** Dispensa subagentes de execução e `SPEC.md` longa, mas **NÃO** dispensa o **Micro-Plano curto inline + Stop Gate** antes de editar arquivos (exceto quando houver bypass explícito do usuário no próprio prompt para ajuste mecânico/trivial).

2. **Planejamento de Funcionalidade ou Refatoração Estrutural:**
   - Criação de novas features, telas, fluxos de navegação ou integração de fontes de dados.
   - **Ação:** Ative `spec-discovery` e/ou `clean-architecture` (ou delegue para um subagente isolado).

3. **Performance Mobile (Flutter):**
   - Rebuilds excessivos, jank em listas/animações, tamanho do app elevado ou descarte de quadros.
   - **Ação:** Ative `clean-architecture` com apoio de `mobile-ux`.

4. **Validação e Entrega:**
   - Criação de testes unitários/integração, lint, cobertura ou preparação para release.
   - **Ação:** Ative `code-quality-tests` (e/ou `dart-collect-coverage`, `flutter-release`).

## Tabela de Roteamento (tarefa → perfil de execução + skills)

Ao delegar para um subagente da sua IDE/CLI (herdando o modelo ativo), escolha o perfil de execução (`execução` para edição/testes isolados, `pesquisa` para leitura/descoberta) e o `Role` abaixo, instruindo leitura de `.agents/skills_library/<skill>/SKILL.md` (skills de stack sob demanda) ou `.agents/skills/<skill>/SKILL.md` (skills core) — no máximo 2 skills por delegação.

| Tarefa | Perfil de Execução | `Role` Sugerido | Skills (ordem de prioridade) |
|---|---|---|---|
| Descobrir escopo, PRD, regras de negócio | `pesquisa` | `Product Discovery Analyst` | `spec-discovery` |
| Design System, tokens e theming | `execução` | `Flutter Theme Architect` | `flutter-design-system`, `mobile-ux` |
| Protótipo visual, 4 estados, ergonomia UX | `execução` | `Flutter UI/UX Designer` | `mobile-ux`, `flutter-design-system` |
| Breakpoints e telas grandes | `execução` | `Flutter Responsive Builder` | `flutter-build-responsive-layout`, `mobile-ux` |
| Inventário de strings / i18n | `execução` | `Flutter Localization Engineer` | `flutter-setup-localization` |
| Estruturar camadas / pureza de domínio | `execução` | `Flutter Clean Arch Architect` | `clean-architecture` |
| Implementar feature (Services/Notifiers) | `execução` | `Flutter Feature Builder` | `flutter-apply-architecture-best-practices`, `flutter-state-riverpod` |
| Modelos/DTOs/Providers gerados (build_runner) | `execução` | `Flutter Codegen Engineer` | `flutter-code-generation`, `flutter-apply-architecture-best-practices` |
| Estado com Riverpod / 4 estados | `execução` | `Flutter Riverpod Engineer` | `flutter-state-riverpod`, `mobile-ux` |
| Navegação, rotas, deep links | `execução` | `Flutter Routing Engineer` | `flutter-setup-declarative-routing` |
| Ambientes, flavors e segurança | `execução` | `Flutter Security & Env Engineer` | `flutter-environments-security` |
| APIs REST de produção (Dio/refresh/retry) | `execução` | `Flutter Network Engineer` | `flutter-networking-dio`, `local-first-data` |
| Chamadas HTTP simples/pontuais | `execução` | `Flutter Network Engineer` | `flutter-use-http-package` |
| Supabase (auth, RLS, storage) | `execução` | `Supabase Flutter Engineer` | `supabase-flutter`, `local-first-data` |
| Banco local, sync offline | `execução` | `Offline-First Data Engineer` | `local-first-data`, `supabase-flutter` |
| Apps Flutter legados (Provider / AppState / SQLite / FTP) | `execução` | `Flutter Legacy Maintainer` | `clean-architecture`, `local-first-data` |
| Refatorar if-else/JSON/sealed | `execução` | `Dart Pattern Matching Engineer` | `dart-use-pattern-matching`, `clean-architecture` |
| Testes RED (unit/widget) | `execução` | `Flutter TDD Tester` | `clean-architecture`, `flutter-add-widget-test` |
| Testes visuais / Golden Tests | `execução` | `Flutter Golden Test Engineer` | `flutter-golden-tests`, `flutter-add-widget-test` |
| Teste E2E em device | `execução` | `Flutter Integration Tester` | `flutter-add-integration-test`, `code-quality-tests` |
| QA, lint, cobertura, autorreparo | `execução` | `Flutter QA & Coverage Validator` | `code-quality-tests`, `dart-collect-coverage` |
| QA Independente no SO Real | `execução` | `QA Independente` | `code-quality-tests` |
| Observabilidade, crashes e pós-deploy | `execução` | `Flutter Observability Engineer` | `flutter-observability`, `harness-evolver` |
| Release, assinatura e CI/CD | `execução` | `Flutter Release Engineer` | `flutter-release`, `mobile-cicd` |
| Publicação em lojas (Play Store / App Store) | `execução` | `Flutter Store Publisher` | `store-publishing`, `flutter-release` |
| React Native: arquitetura Expo Router / Zod | `execução` | `RN Expo Architect` | `rn-expo-architecture`, `rn-state-data` |
| React Native: UI NativeWind / 4 estados / a11y | `execução` | `RN UI Builder` | `rn-ui-nativewind`, `rn-expo-architecture` |
| React Native: TanStack Query / Zustand / offline | `execução` | `RN Data & State Engineer` | `rn-state-data`, `rn-expo-architecture` |
| React Native: testes Jest/RNTL e QA | `execução` | `RN QA Tester` | `rn-testing-qa` |
| React Native: build EAS / OTA / lojas | `execução` | `RN Release Engineer` | `rn-release-eas`, `rn-testing-qa` |
| Web: landing page / conversão / copy | `execução` | `Web Conversion Designer` | `web-landing-conversion`, `web-responsive-ui` |
| Web: UI responsiva Tailwind / a11y | `execução` | `Web UI Engineer` | `web-responsive-ui`, `web-performance-seo` |
| Web: Core Web Vitals / SSR / SEO | `execução` | `Web Perf & SEO Engineer` | `web-performance-seo` |
| Commit semântico | `execução` | `Git Release Committer` | (nenhuma — usa `git diff` e pt-BR) |

## Protocolo de Decisão
- Nunca carregue mais de duas skills simultaneamente no mesmo turno ou subagente.
- No briefing de todo subagente, inclua explicitamente: *"Leia `.agents/skills_library/<skill>/SKILL.md` (ou `.agents/skills/<skill>/SKILL.md` para skills core) antes de executar."*
- Garanta que as regras contidas no arquivo de diretrizes na raiz do projeto (`AGENTS.md` por padrão, ou o arquivo configurado em `-EntryFile`/`--entry-file`) sejam o teto máximo de conformidade.
