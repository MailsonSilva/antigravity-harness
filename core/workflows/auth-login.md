# Workflow: Login, Autenticação e Controle de Sessão (`auth-login`)

**Gatilho:** Implementação ou alteração de login, cadastro, logout, refresh token, biometria, SSO/OAuth ou RBAC/RLS.
**Política de Modelo:** `inherit` (todos os papéis herdam o modelo da IDE).

## 1. Stop Gate & Descoberta Rápida
Antes de editar qualquer arquivo (**Stop Gate ativo**):
- Inspecionar stack real (`pubspec.yaml` / `package.json`), provedor de auth (ex.: Supabase Auth, Firebase, REST/JWT, OAuth) e armazenamento seguro (`flutter_secure_storage`, `expo-secure-store`, cookies `HttpOnly`).
- Apresentar Micro-Plano com: fluxo de sessão, expiração/refresh, tratamento offline, Guardrails Negativos e plano de testes.

## 2. Guardrails de Segurança (Módulo `security`)
- **Zero segredos hardcoded** e zero tokens em logs, URLs ou `SharedPreferences`/`localStorage` quando exigir armazenamento seguro.
- Tratar explicitamente os 4 estados (`Loading`, `Empty`, `Error` com mensagem neutra sem enumerar usuários, `Success`).
- Proteger rotas privadas, invalidar sessão no logout e limpar caches locais sensíveis.
- Garantir policies de autorização no backend (ex.: RLS / middleware server-side).

## 3. Execução TDD em Worktree & Validação
1. Criar worktree (`worktree.ps1 create <card-id>` / `worktree.sh create <card-id>`).
2. **RED:** testes cobrindo credencial inválida, expiração/refresh, logout, erro de rede e acesso negado.
3. **GREEN:** implementação mínima via `backend` + `frontend` (lendo no máx. 2 skills de `.agents/skills_library/`).
4. **Validação Independente (`commit_sha`):** `qa-independent` roda `verify.ps1` / `verify.sh` + `security` + `reviewer`.
5. **Pós-`PR_READY`:** acionar `harness-evolver` se houver retrabalho ou armadilha de auth recorrente.
