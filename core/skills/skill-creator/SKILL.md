---
name: skill-creator
description: "Criação, auditoria e otimização de novas skills para o Antigravity Harness. Use quando o usuário pedir para criar, formalizar ou refatorar uma habilidade técnica, workflow de engenharia ou diretriz de arquitetura."
category: "Meta-Engenharia & Scaffolding"
---

# Skill: Canonical Skill Creator & Scaffolding

## 1. Quando Acionar Esta Skill
- Sempre que uma nova tecnologia, biblioteca ou regra de negócio precisar ser padronizada no repositório.
- Quando o usuário solicitar explicitamente: "crie uma skill para X", "adicione suporte a Y".
- Durante o ciclo `harness-evolver` para registrar aprendizados obtidos após resolução de bugs complexos.

## 2. Princípios de Redação Canônica (Padrão Progressive Disclosure)
1. **Critérios Estritos de Ativação (Triggering)**:
   - A descrição no frontmatter YAML deve declarar explicitamente **O QUE** a skill faz e **QUANDO** deve ser acionada, além de quando **NÃO** deve ser usada, prevenindo falsos positivos (*over-triggering*).
2. **Densa e Autocontida**:
   - Uma skill não deve se resumir a conselhos genéricos. Ela deve conter topologia de pastas, guardrails estritos, código canônico em Dart 3 / Flutter e lista de antipadrões proibidos.
3. **Localização Canônica (v4 Modular)**:
   - No repositório-fonte do harness: salve em `profiles/<perfil>/skills/<id>/SKILL.md` (ou `core/skills/<id>/SKILL.md` se for transversal).
   - No projeto consumidor: salve skills customizadas do projeto em `.agents/skills/<id>/SKILL.md` (preservadas em atualizações).

## 3. Template Canônico Obrigatório

````markdown
---
name: [identificador-kebab-case]
description: [Gatilhos específicos: O QUE faz e QUANDO usar com verbos de ação]
category: [Categoria Técnica]
---

# Skill: [Nome da Habilidade]

## 1. Quando Acionar Esta Skill
- [Gatilho 1]
- [Gatilho 2]
- NÃO acione quando: [Contra-indicação explícita]

## 2. Arquitetura e Diretrizes Técnicas
- [Regra de isolamento de camadas]
- [Regras de dependências e imports permitidos]

## 3. Código Canônico (Dart 3 / Flutter)
```dart
// Exemplo real, completo e compilável
```

## 4. Antipadrões Proibidos
- ❌ [Antipadrão 1 e por que quebra o sistema]
- ❌ [Antipadrão 2]
````

## 4. Compatibilidade com Google Research Harness² (`SurfaceSpec`)
Toda `SKILL.md` deve passar na validação real de `upstream/harness2` (`harness2.core.tree.validate`):
- `name:` obrigatório no frontmatter YAML e **idêntico ao nome do diretório** (`must_match` em OpenCode).
- `description:` obrigatória dentro dos **primeiros 600 caracteres** do arquivo.
- Sem chaves Jinja não escapadas (`{{`, `{%`, `{#`) na `description:` ou em arquivos *always-on* (`assert_jinja_safe`).
- Se a skill invocar `python3 scripts/<arquivo>.py`, o script deve existir na árvore e compilar sem erros de sintaxe.
- Toda skill precisa estar referenciada pelo nome no texto *always-on* (o bridge gera automaticamente as linhas de gatilho a partir da `description:`). Skills não referenciadas são rejeitadas como *dead weight*.

## 5. Procedimento de Registro no Harness
Após gerar o arquivo `SKILL.md`:
1. Grave no diretório canônico (`profiles/<perfil>/skills/<id>/SKILL.md`, `core/skills/<id>/SKILL.md` ou `.agents/skills/<id>/SKILL.md` no app).
2. Registre o nome da skill em `profiles/<perfil>/profile.yaml` (se pertencer a um perfil).
3. Adicione o roteamento na tabela de `antigravity-skill-orchestrator/SKILL.md` (`TypeName`, `Role` e prioridade da skill, máx. 2 skills por linha).
4. Execute `py bridge/harness2_bridge.py validate --profile all --surface both --jinja-safe` e confirme exit code `0`.
