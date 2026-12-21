---
name: rn-ui-nativewind
description: Construção de UI responsiva em React Native com NativeWind, design tokens semânticos Light/Dark, os 4 estados obrigatórios de tela, SafeArea, ergonomia de toque e acessibilidade. Use ao criar ou refatorar telas e componentes RN.
category: UI/UX & Mobile
---

# Skill: UI React Native com NativeWind & 4 Estados

## 1. Quando Acionar Esta Skill
- Criação/refatoração de telas, componentes reutilizáveis, listas ou formulários em React Native.
- Ajustes de responsividade, SafeArea, teclado, tema Light/Dark ou acessibilidade.
- NÃO acione para lógica de cache/query ou Zustand (use `rn-state-data`).

## 2. Padrões Obrigatórios
1. **Tokens semânticos:** use classes definidas no `tailwind.config` / variáveis CSS do tema; zero cor hex solta em componentes de feature.
2. **4 estados em toda tela assíncrona:** `Loading` (skeleton/spinner), `Empty` (mensagem + ação), `Error` (feedback amigável + botão *Tentar novamente*) e `Success`.
3. **Ergonomia & Plataforma:** envolva telas em `SafeAreaView`, formulários em `KeyboardAvoidingView`, alvos de toque mínimos de 44×44dp e `accessibilityLabel` em botões de ícone.
4. **Performance de listas:** use `FlashList` ou `FlatList` com `keyExtractor` estável.

## 3. Antipadrões Proibidos
- ❌ Renderizar listas grandes com `ScrollView` + `.map()`.
- ❌ Esquecer estado `Empty` ou `Error` com retry em chamadas de rede.
- ❌ Deixar botões apenas com ícone sem `accessibilityLabel` e `accessibilityRole="button"`.
