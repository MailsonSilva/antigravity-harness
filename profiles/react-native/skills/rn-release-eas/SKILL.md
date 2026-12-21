---
name: rn-release-eas
description: Pipeline de build, publicação nas lojas e atualizações OTA em React Native com Expo EAS (EAS Build, EAS Submit, EAS Update). Use ao configurar eas.json, versionamento, builds preview/production ou publicar correções OTA.
category: Release & CI/CD
---

# Skill: Release & OTA com Expo EAS

## 1. Quando Acionar Esta Skill
- Configuração de perfis `development`, `preview` e `production` em `eas.json`.
- Geração de builds Android (AAB/APK) e iOS (IPA), envio para Play Store / TestFlight ou publicação OTA via `eas update`.

## 2. Checklist Pré-Release
- [ ] `npx tsc --noEmit`, `npm run lint` e `npm test -- --ci --watchAll=false` com exit code `0`.
- [ ] Versão (`version`) e `runtimeVersion` consistentes em `app.json` / `app.config.ts`.
- [ ] Nenhum segredo hardcoded no código ou em `EXPO_PUBLIC_*`.
- [ ] Variáveis de ambiente configuradas nos secrets/environments do EAS.
- [ ] Confirmar se houve mudança nativa (dependência nova/plugin): se **sim**, rode `eas build`; se **não** (apenas JS/UI/assets), `eas update` é suficiente.

## 3. Antipadrões Proibidos
- ❌ Publicar `eas update` contendo alteração de biblioteca nativa incompatível com o binário em loja.
- ❌ Subir build de produção sem validar em perfil `preview` ou TestFlight/Internal Testing.
