---
name: code-quality-tests
description: TDD estrito (Red-Green-Refactor), testes unitários de serviços de domínio, isolamento de SQLite em memória (sqflite_common_ffi) e contratos anti-regressão.
category: Qualidade & Testes
---

# Skill: Strict TDD & Isolamento de Testes em Flutter

## 1. Fluxo Obrigatório Red-Green-Refactor
1. **RED**: Crie o arquivo `*_test.dart` reproduzindo o bug ou validando o novo requisito. Rode `flutter test <caminho>` e confirme que FALHOU.
2. **GREEN**: Escreva o código de produção mínimo para satisfazer o teste.
3. **REFACTOR**: Elimine duplicações, rode `dart analyze` e confirme 0 warnings.

## 2. Regra Crítica para Testes com SQLite (`sqflite_common_ffi`)
Nunca compartilhe o mesmo arquivo `.db` físico entre testes paralelos (isso causa `database is locked`). Use banco em memória isolado por cada teste:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await criarSchemaDeTeste(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('Deve calcular o mesmo preço na listagem e no detalhe do produto', () async {
    // Arrange, Act, Assert
  });
}
```

## 3. Protocolo de QA Independente no SO Real
Quando acionado como subagente **`QA Independente`** (modo somente-verificação):
1. **Somente Verificação:** é proibido editar arquivos de produção em `lib/` ou mascarar testes para fazê-los passar.
2. **Nível 1 — Obrigatório (Host OS):**
   - Windows: execute `.\.agents\scripts\verify.ps1` (com `-SkipFormat` somente se explicitamente autorizado).
   - Linux/macOS: execute `./.agents/scripts/verify.sh`.
   - Valide `git status --short` e `git diff --stat` garantindo que nenhum Guardrail Negativo foi violado.
3. **Nível 2 — Condicional (Device/AVD):**
   - Cheque o `pubspec.yaml` antes de exigir `integration_test` ou `patrol` (nunca assuma dependência não instalada).
   - Verifique devices com `adb devices` / `flutter devices`. Sem device/AVD conectado em modo `auto`, registre explicitamente: `"Nível 2 não executado: nenhum device/AVD conectado"`.
4. **Formato Obrigatório de Saída:**
```markdown
### Laudo QA Independente
- **Veredito:** `APROVADO` | `REPROVADO`
- **SO / Ambiente:** [Windows PowerShell 5.1 / Linux / macOS] | Device/AVD: [id ou "nenhum"]
- **Comandos executados (com exit code):**
  - `.\.agents\scripts\verify.ps1` → exit `0`
  - `git diff --stat` → apenas arquivos no escopo? [SIM/NÃO]
- **Critérios de Aceitação:**
  - [Critério 1]: PASS / FAIL — evidência
- **Violação de Guardrails Negativos:** Nenhuma | [listar arquivos]
- **Bloqueios / Falhas (se REPROVADO):** stack trace / arquivo:linha / reprodução mínima
```
