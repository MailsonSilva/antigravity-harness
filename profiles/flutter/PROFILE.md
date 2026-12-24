# Diretrizes Específicas: Flutter (Mobile & SaaS Offline-First)

---

## 1. Arquitetura de Camadas (Clean / MVVM)
Adote estrutura modular estrita por feature:

```text
lib/
├── core/                  # Serviços globais, DB local, tema e utilitários
│   ├── config/            # AppEnv (--dart-define-from-file)
│   ├── database/          # SQLite (migrations, helpers, DAOs)
│   ├── network/           # Clientes Dio / HTTP / Supabase SDK
│   ├── observability/     # CrashReporter (Sentry/Crashlytics) e handlers globais
│   └── theme/             # Design Tokens, tipografia e estilos
├── features/
│   └── [feature_name]/
│       ├── data/          # Models, DTOs (.freezed/.g), DataSources e Repositórios concretos
│       ├── domain/        # Entidades puras e Interfaces de repositório
│       └── presentation/  # Telas, Widgets e AsyncNotifiers
└── main.dart
```

### Regras de Dependência
- **Domain**: Dart puro, sem imports de Flutter, widgets ou pacotes externos de UI/rede/banco.
- **Presentation**: Depende exclusivamente do Domain e de seus próprios Notifiers/Controllers. Nunca chama SQLite ou APIs diretamente do Widget.
- **Data**: Implementa as interfaces do Domain, tratando mapeamentos, erros e cache local.

---

## 2. Padrão dos 4 Estados de UI
Todo ecrã ou componente que consome dados assíncronos deve tratar explicitamente:
1. **Loading**: Indicador de progresso ou shimmer skeleton contextual.
2. **Empty**: Mensagem amigável + Call to Action claro para inclusão do primeiro item.
3. **Error**: Mensagem clara em pt-BR + botão obrigatório de "Tentar Novamente".
4. **Success**: Renderização limpa dos dados, com paginação ou scroll infinito sob demanda.

---

## 3. Persistência Offline-First (SQLite Local)
- **Migrations Versionadas**: Nunca altere a estrutura do banco em produção diretamente; use scripts de migração sequenciais no `onUpgrade`.
- **Índices Compostos**: Adicione índices para colunas usadas frequentemente em filtros (`WHERE`), ordenações (`ORDER BY`) ou chaves estrangeiras.
- **Operações em Lote**: Mutações em massa devem rodar dentro de transações com `batch.commit(noResult: true)`.
- **Testes em Memória**: Repositórios e DAOs locais devem ser testados via `sqflite_common_ffi` com `databaseFactoryFfi` (sem necessidade de emulador físico).

---

## 4. Ergonomia, Design System e UI Mobile (Regra Inegociável)
- **Fonte Única Visual:** É **obrigatório** ler `_references/brand/DESIGN_SYSTEM.md` antes de criar ou editar qualquer widget ou tela.
- **Proibição Estrita de Valores Hardcoded em UI:** É **estritamente proibido** usar cores literais (`Color(0x...)`, `Colors.blue`, etc., exceto `Colors.transparent`), `TextStyle` com `fontSize`/`fontFamily` hardcoded ou números mágicos de espaçamento/borda nos diretórios configurados em `workspaces.mobile.design_system_dirs` em `.agents/harness.yaml` (padrão `lib/features/`, ou `lib/pages/`, `lib/components/`, `lib/widgets/` quando auto-detectados). Tudo deve vir de `Theme.of(context)` (`colorScheme`, `textTheme`) ou `ThemeExtension` (`context.tokens` em `lib/core/theme/`).
- **Coexistência Controlada em Projetos Legados/Em Migração:** Paths são relativos a `workspaces.mobile.path` em `.agents/harness.yaml`. Módulos antigos ainda não migrados podem ser listados temporariamente em `workspaces.mobile.design_system_ignore`; todo código novo ou refatorado deve permanecer fora da lista de exclusão e aderir ao `_references/brand/DESIGN_SYSTEM.md`.
- **Área Mínima de Toque**: Todo elemento interativo deve ter no mínimo **48x48 dp**.
- **Performance**: Use construtores `const` sempre que o widget não contiver estado mutável.

---

## 5. Gatilhos de Skills por Etapa do Ciclo
> **Sem Lock-in de Stack:** Verifique `pubspec.yaml` antes de ativar skills de estado, rede, codegen ou BaaS. Projetos legados com `Provider`/`AppState`, `http`, `sqflite` ou FTP usam `clean-architecture` + `local-first-data` + `flutter-use-http-package` sem exigir migração para `Riverpod`/`Freezed`/`Dio`/`Supabase`.
- **Camadas & Fluxo**: `clean-architecture` (fronteiras/Result) + `flutter-apply-architecture-best-practices` (Services/Notifiers); `flutter-state-riverpod` apenas quando `riverpod` existir no `pubspec.yaml`.
- **Design System & UX**: `flutter-design-system` (`lib/core/theme/` e `ThemeExtension`) + `mobile-ux` (4 estados e ergonomia 48dp).
- **Codegen**: `flutter-code-generation` apenas quando o projeto usar `freezed`, `json_serializable` ou `@riverpod` (`build_runner`).
- **Rede & BaaS**: `flutter-networking-dio` quando `dio` estiver no `pubspec.yaml`; `flutter-use-http-package` para `http`/chamadas simples; `supabase-flutter` somente quando `supabase_flutter` estiver instalado.
- **Ambientes & Secrets**: `flutter-environments-security` para flavors (`dev`, `staging`, `prod`), `--dart-define-from-file` e `.gitignore`.
- **Qualidade & Regressão Visual**: `flutter-add-widget-test`, `flutter-golden-tests` (contra `_references/screens/`) e `flutter-add-integration-test` (`integration_test` ou `patrol`, somente se presente no `pubspec.yaml`).
- **Observabilidade Pós-Deploy**: `flutter-observability` (`FlutterError.onError`, `PlatformDispatcher.instance.onError`, Sentry/Crashlytics e retroalimentação para `PROJECT_BRAIN.md` / `HARNESS_FEEDBACK.md`).

---

## 6. Loop Obrigatório de Verificação (Flutter Gate + QA Independente)
Antes de finalizar qualquer tarefa (`done`), execute o gate unificado (Design System Gate em `design_system_dirs`, `dart format --output=none --set-exit-if-changed .`, `dart analyze` e `flutter test -j 1`) e valide o resultado via subagente **`QA Independente`** (modo somente-verificação, proibido de editar `lib/`):
```powershell
# Windows (PowerShell) — use -SkipFormat apenas se autorizado no escopo legado
.\.agents\scripts\verify.ps1
```
```bash
# Linux / macOS / CI — use --skip-format apenas se autorizado no escopo legado
./.agents/scripts/verify.sh
```
Equivalente manual: `dart format --output=none --set-exit-if-changed .`, `dart analyze` (0 avisos) e `flutter test -j 1` (100% verde). Testes E2E (`integration_test` ou `patrol`) só devem ser exigidos se constarem no `pubspec.yaml`. Proibido concluir tarefas sem `Veredito: APROVADO` no laudo do QA Independente.
