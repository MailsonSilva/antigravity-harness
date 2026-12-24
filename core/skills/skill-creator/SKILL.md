---
name: skill-creator
description: "Criação, auditoria e otimização de novas skills para o harness v5. Use quando o usuário pedir para criar, formalizar ou refatorar uma habilidade técnica, workflow de engenharia ou diretriz de arquitetura."
category: "Meta-Engenharia & Scaffolding"
---

# Skill: Canonical Skill Creator & Scaffolding

## 1. Quando Acionar Esta Skill
- Sempre que uma nova tecnologia, biblioteca ou regra de negócio precisar ser padronizada no repositório.
- Quando o usuário solicitar explicitamente: "crie uma skill para X", "adicione suporte a Y".
- Durante o ciclo `harness-evolver` para registrar aprendizados obtidos após resolução de bugs complexos.

## 2. Princípios de Redação Canônica (Progressive Disclosure)
1. **Critérios Estritos de Ativação (Triggering)**:
   - A descrição no frontmatter YAML deve declarar explicitamente **O QUE** a skill faz e **QUANDO** deve ser acionada, além de quando **NÃO** deve ser usada, prevenindo falsos positivos (*over-triggering*).
2. **Densa, Enxuta e Autocontida**:
   - Evite conselhos genéricos. Inclua topologia de pastas, guardrails claros, exemplo canônico na stack da skill e antipadrões proibidos.
3. **Localização Canônica (v5 Modular)**:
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

## 3. Exemplo Canônico (na stack da skill)
```text
// Exemplo real, mínimo e verificável
```

## 4. Antipadrões Proibidos
- ❌ [Antipadrão 1 e por que quebra o sistema]
- ❌ [Antipadrão 2]
````

## 4. Regras de Contrato (Validadas por `tests/harness_v5_contract.Tests.ps1`)
Toda `SKILL.md` deve seguir:
- `name:` obrigatório no frontmatter YAML e **idêntico ao nome do diretório**.
- `description:` obrigatória e concisa dentro dos **primeiros 600 caracteres** do arquivo.
- Sem nomes fixos de modelos ou fornecedores de LLM/IDE (mantendo o harness 100% agnóstico).

## 5. Procedimento de Registro no Harness
Após gerar o arquivo `SKILL.md`:
1. Grave no diretório canônico (`profiles/<perfil>/skills/<id>/SKILL.md`, `core/skills/<id>/SKILL.md` ou `.agents/skills/<id>/SKILL.md` no app).
2. Registre o nome da skill em `profiles/<perfil>/profile.yaml` (se pertencer a um perfil).
3. Adicione o roteamento na tabela de `antigravity-skill-orchestrator/SKILL.md` (perfil de execução, `Role` e prioridade da skill, máx. 2 skills por linha).
4. Execute `Invoke-Pester .\tests\` e confirme exit code `0`.
