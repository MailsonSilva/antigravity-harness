---
name: rn-testing-qa
description: Testes TDD (RED-GREEN) em React Native com Jest e React Native Testing Library (RNTL), mocks determinísticos de rede/hooks e checklist de QA independente com tsc, lint e testes. Use ao criar testes ou validar entregas RN.
category: Qualidade & Testes
---

# Skill: Testes TDD & QA em React Native (Jest + RNTL)

## 1. Quando Acionar Esta Skill
- Escrita de testes unitários (regras/schemas/stores) e testes de componentes (RNTL) em modo TDD (`RED → GREEN`).
- Execução do `QA Independente` validando tipos, lint, testes e ausência de regressões.

## 2. Estratégia de Testes
1. Teste comportamento visível ao usuário (`getByRole`, `getByText`, `getByLabelText`, `fireEvent.press`), nunca detalhes internos de estado.
2. Valide os 4 estados (`Loading`, `Empty`, `Error` com retry e `Success`) nos componentes de feature.
3. Isole `QueryClient` por teste com `retry: false` para execução rápida e determinística.
4. No `QA Independente`, execute `npx tsc --noEmit`, `npm run lint` e `npm test -- --ci --watchAll=false`, reportando exit codes reais.

## 3. Antipadrões Proibidos
- ❌ Mockar hooks inteiros a ponto de o teste não exercitar o componente real.
- ❌ Usar `sleep` / timeouts arbitrários em vez de `waitFor` / `findByText`.
- ❌ Declarar QA aprovado sem rodar `tsc`, `lint` e testes com exit code 0.
