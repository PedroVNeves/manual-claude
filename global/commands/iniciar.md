---
description: Começar a trabalhar - projeto novo ou existente
argument-hint: "[caminho do projeto]"
---

Siga o manual (`~/.claude/manual-claude/MANUAL.md`). Pergunte, nunca suponha.
Argumento recebido (pode estar vazio): $ARGUMENTS

## Passo 1 - Novo ou existente?

Pergunte com opções:
- **Projeto existente**
- **Projeto novo**

---

## Se for PROJETO EXISTENTE

1. **Qual projeto?** Se veio um caminho no argumento, confirme. Se não, pergunte,
   oferecendo o diretório atual como opção. Não comece a ler antes de confirmar.
2. **Ler e entender** (sem alterar nada):
   - `README*`, `CLAUDE.md`, `.claude/memoria/*`, `specs/`, `docs/`
   - manifestos (package.json, pyproject.toml, requirements.txt, go.mod, Cargo.toml etc.)
   - estrutura de pastas (2-3 níveis), pontos de entrada, configuração de testes e lint
   - `git log --oneline -20` e `git status`, se for repositório git
3. **Mostrar o que entendeu**: o que o projeto é, stack, estrutura, como roda, como
   testa, estado atual, o que parece incompleto. Separe o que é **fato lido** do que é
   **dúvida**.
4. **Perguntar** (em rodadas de até 4 perguntas):
   - Qual o objetivo do projeto e o que você quer fazer nele agora?
   - O que eu entendi errado ou está faltando?
   - **Você tem algum documento que defina o projeto?** (spec, PRD, briefing, proposta,
     requisitos, protótipo, design, PDF, links). Se tiver, peça o caminho e leia tudo
     antes de seguir. Resuma o documento e confirme o entendimento.
   - As dúvidas específicas que surgiram na leitura.
5. **Preferências** (só as que ainda não estão em `preferencias.md`):
   - Commits: idioma, padrão (Conventional Commits? emoji? livre?), exemplo de mensagem.
   - Branches: trabalhar direto na main ou criar branch por tarefa?
   - A pasta `.claude/memoria/` deve ser versionada no git ou ficar no `.gitignore`?
   - Testes: existem? Devo criar testes junto com cada passo?
   - Qualquer outra preferência de código ou de comunicação.
6. **Criar/atualizar a memória**: diga quais arquivos vai criar ou mudar e peça OK.
   Use os modelos de `~/.claude/manual-claude/templates/memoria/`. Preencha com o que
   foi lido e respondido. Registre os documentos recebidos em `projeto.md` (caminho +
   resumo).
7. **CLAUDE.md do projeto**: se não existe, proponha criar a partir de
   `~/.claude/manual-claude/templates/CLAUDE.projeto.md`. Se existe, mostre as mudanças
   (principalmente os imports da memória) e peça aprovação.
8. Pergunte se quer commitar esses arquivos (seguindo as regras de commit do manual).
9. Termine perguntando qual a primeira tarefa e sugira `/tarefa`.

---

## Se for PROJETO NOVO

1. **Entender a ideia** (rodadas de até 4 perguntas, até ficar claro):
   - Nome do projeto e uma frase do que ele é.
   - Objetivo / problema que resolve e para quem.
   - O que é o MVP: o mínimo que precisa existir para ser útil. O que fica de fora.
   - Tem prazo, restrições, orçamento, hospedagem já definida?
   - **Você tem algum documento** (briefing, proposta, requisitos, design, referências)?
     Se tiver, leia tudo e confirme o entendimento.
2. **Stack**: pergunte se já tem a stack definida. Se não, apresente 2-3 opções com
   prós e contras para esse caso e uma recomendação, e deixe o usuário escolher.
3. **Onde criar**: pergunte o caminho da pasta. Pergunte se deve rodar `git init` e se
   já existe repositório remoto.
4. **Preferências**: as mesmas do item 5 do projeto existente.
5. **Princípios do projeto**: proponha de 3 a 6 princípios (ex.: "simples antes de
   flexível", "acessível", "sem dependências pesadas") e peça para o usuário ajustar.
   Eles vão para `projeto.md`.
6. **Resumo final**: mostre tudo que foi decidido e peça confirmação.
7. **Criar** (depois do OK): pasta, `.gitignore` adequado à stack, `README.md` curto,
   `CLAUDE.md` (modelo `CLAUDE.projeto.md`), `.claude/memoria/*` preenchida,
   pasta `specs/`. Não gere código da aplicação ainda: isso vem pelo `/tarefa`.
8. Pergunte se quer o commit inicial e proponha a mensagem.
9. Sugira a primeira tarefa (normalmente a estrutura base do MVP) via `/tarefa`.
