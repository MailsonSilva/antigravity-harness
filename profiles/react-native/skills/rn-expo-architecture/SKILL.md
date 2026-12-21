---
name: rn-expo-architecture
description: Arquitetura feature-first com Expo Router, TypeScript estrito, contratos Zod, separação entre rotas e serviços e boas práticas de variáveis EXPO_PUBLIC_. Use ao estruturar projetos ou novas features em React Native.
category: Arquitetura & Mobile
---

# Skill: Arquitetura Expo Router & TypeScript Estrito

## 1. Quando Acionar Esta Skill
- Criação de nova feature, rota file-based, layout aninhado ou deep link com Expo Router.
- Definição de contratos TypeScript, schemas Zod e camada de serviços.
- NÃO acione para estilização NativeWind (use `rn-ui-nativewind`) ou deploy EAS (use `rn-release-eas`).

## 2. Regras de Camadas
- `src/app/` contém apenas arquivos de rota, leitura de params e composição de telas; regra de negócio e chamadas de rede ficam em `src/features/<nome>/`.
- Ative `"strict": true` em `tsconfig.json` e prefira `unknown` + validação Zod em bordas de API.
- Segredos privados nunca usam prefixo `EXPO_PUBLIC_`.

## 3. Exemplo Canônico (Schema + Service)
```ts
import { z } from 'zod';

export const TaskSchema = z.object({
  id: z.string().uuid(),
  title: z.string().min(1),
  completed: z.boolean(),
});

export type Task = z.infer<typeof TaskSchema>;

export async function parseTaskList(payload: unknown): Promise<Task[]> {
  return z.array(TaskSchema).parse(payload);
}
```

## 4. Antipadrões Proibidos
- ❌ Usar `any` para silenciar erro do TypeScript em respostas de API.
- ❌ Chamar `fetch` ou cliente Supabase diretamente dentro de componentes de tela em `src/app/`.
- ❌ Armazenar tokens/chaves de serviço no bundle JS (`EXPO_PUBLIC_SERVICE_ROLE_KEY`).
