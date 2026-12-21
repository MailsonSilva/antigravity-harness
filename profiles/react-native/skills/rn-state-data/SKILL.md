---
name: rn-state-data
description: Gerenciamento de estado e dados em React Native com TanStack Query (server state), Zustand (client state) e persistência local (MMKV, AsyncStorage ou expo-sqlite) com suporte offline. Use ao integrar APIs, cache ou estado global.
category: Estado & Dados
---

# Skill: Estado & Dados (TanStack Query + Zustand + Local Storage)

## 1. Quando Acionar Esta Skill
- Consumo de APIs REST/Supabase com cache, invalidação, paginação ou optimistic updates.
- Estado global de UI/sessão (Zustand) ou persistência offline local (MMKV / `expo-sqlite`).
- NÃO acione para layout visual ou estilização (use `rn-ui-nativewind`).

## 2. Divisão Estrita de Estado
- **Server State → TanStack Query:** `useQuery` / `useMutation`, `queryKey` estruturada por domínio (`['tasks', filter]`), invalidação seletiva após mutações.
- **Client State → Zustand:** estado efêmero de UI, filtros locais, rascunhos e preferências; use selectors atômicos (`useStore((s) => s.item)`) para evitar re-renders.
- **Storage Local:** `react-native-mmkv` para chave-valor rápido (preferências/cache leve), `expo-secure-store` para tokens/credenciais e `expo-sqlite` para coleções offline consultáveis.

## 3. Antipadrões Proibidos
- ❌ Guardar respostas inteiras de API em `useState` ou Zustand duplicando cache do TanStack Query.
- ❌ Armazenar JWT/refresh token em `AsyncStorage` sem criptografia (use `expo-secure-store`).
- ❌ Assinar o store Zustand inteiro (`const state = useStore()`) em telas pesadas.
