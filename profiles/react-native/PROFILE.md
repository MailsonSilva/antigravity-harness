# Diretrizes Específicas: React Native (Expo / TypeScript / NativeWind)

---

## 1. Arquitetura Feature-First (Expo Router)
Adote **Expo** com **TypeScript estrito** (`"strict": true`) e organização por feature:

```text
src/
├── app/                   # Rotas Expo Router (file-based), layouts (_layout.tsx) e deep links
├── features/
│   └── <feature>/
│       ├── components/    # Componentes de UI exclusivos da feature
│       ├── hooks/         # Hooks de aplicação (TanStack Query / Zustand)
│       ├── services/      # Chamadas de API / repositórios (sem UI)
│       ├── types.ts       # Contratos TypeScript / schemas Zod
│       └── __tests__/     # Testes unitários e de componente (RNTL)
├── components/ui/         # Design System reutilizável (NativeWind + tokens)
├── lib/                   # Cliente HTTP/Supabase, storage local, queryClient e helpers
└── theme/                 # Tokens semânticos (cores Light/Dark, espaçamentos, tipografia)
```

### Regras Invioláveis
- **Zero `any` implícito ou explícito** fora de adapters de terceiros isolados; valide payloads externos com `zod`.
- **Variáveis de ambiente:** segredos ficam apenas no servidor/backend; variáveis expostas no app usam prefixo `EXPO_PUBLIC_`.
- **Separação de estado:** server state em **TanStack Query**, UI/app state local em **Zustand** (evite Context gigante que re-renderiza o app inteiro).
- **4 estados obrigatórios de tela:** `Loading`, `Empty`, `Error` (com ação de retry) e `Success`.

---

## 2. UI, Performance & Acessibilidade
- Estilize com **NativeWind** usando design tokens; evite cores hex hardcoded fora de `src/theme/`.
- Listas longas usam `FlashList` (ou `FlatList` com `keyExtractor`, `initialNumToRender` e callbacks memoizados), nunca `.map()` dentro de `ScrollView`.
- Área mínima de toque: `44–48dp`; use `SafeAreaView` e `KeyboardAvoidingView` onde aplicável.
- Animações e gestos com `react-native-reanimated` e `react-native-gesture-handler` na UI thread.
- Respeite labels de acessibilidade (`accessibilityLabel`, `accessibilityRole`) e contraste WCAG AA.

---

## 3. Releases & OTA (Expo EAS)
- Builds nativos e submissões via **EAS Build** / **EAS Submit** (`eas.json` com perfis `development`, `preview`, `production`).
- Correções puramente JS/UI/assets podem ser enviadas via **EAS Update (OTA)**; mudanças em dependências nativas ou `app.json` exigem novo build.

---

## 4. Loop Obrigatório de Verificação (React Native Gate)
Antes de mover qualquer task para `done` (ou no `QA Independente`):
```bash
# 1. Checagem estática de tipos TypeScript
npx tsc --noEmit

# 2. Lint (ESLint / Expo Lint)
npm run lint

# 3. Testes automatizados (quando configurados)
npm test -- --ci --watchAll=false
```
Proibido concluir tarefas se houver erro de tipo, falha de lint ou teste quebrado.
