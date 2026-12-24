# Workflow: Pipelines de CI/CD, Build e Release (`ci-cd-pipeline`)

**Gatilho:** Criação/ajuste de workflows de CI (GitHub Actions, GitLab CI, EAS, Fastlane), validação de PR, versionamento, assinatura ou preparação de release.
**Política de Modelo:** `inherit` (todos os papéis herdam o modelo da IDE).

## 1. Stop Gate & Alinhamento
Antes de editar arquivos de pipeline ou scripts de build (**Stop Gate ativo**):
- Inspecionar stack real, arquivos de CI existentes (`.github/workflows/`, `eas.json`, `fastlane/`), segredos esperados (apenas nomes, nunca valores) e destinos de build.
- Apresentar Micro-Plano com Guardrails Negativos (não disparar deploy em produção automaticamente).

## 2. Etapas do Pipeline Canônico
1. **Lint & Segurança:** execução de `security` (checagem de segredos e permissões mínimas no CI `permissions: read-all` por padrão).
2. **Quality Gate Multi-Stack:** invocar `.agents/scripts/verify.sh` (Linux/macOS) ou `.agents/scripts/verify.ps1` (Windows) atrelado ao `commit_sha` do PR.
3. **Build & Artefato:** build reproduzível por ambiente (`dev`/`staging`/`prod`) com cache controlado e assinatura via secrets do provedor de CI.
4. **Handoff Humano:** publicar checklist de release e status `PR_READY`; **merge em produção e publicação em loja exigem aprovação humana explícita**.

## 3. Verificação & Pós-`PR_READY`
- Validar sintaxe dos workflows/scripts e rodar o gate local (`verify.ps1` / `verify.sh`).
- Acionar `harness-evolver` após o fechamento caso surjam falhas recorrentes de CI ou ambiente.
