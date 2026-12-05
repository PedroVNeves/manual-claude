---
description: Revisão independente do código feito hoje, por um agente com contexto do zero
argument-hint: "[escopo opcional: 'semana', 'HEAD~5..HEAD', caminho de pasta]"
---

O objetivo é uma revisão **sem a influência desta conversa**. Você só prepara o escopo,
chama o agente e apresenta o resultado. Não revise o código você mesmo e não dê sua
opinião sobre ele antes do agente.

Escopo pedido (pode estar vazio): $ARGUMENTS

## 1. Definir o escopo

- Sem argumento: commits de hoje.
  - `git log --since=midnight --reverse --format="%H %ad %s" --date=iso`
  - Base = pai do primeiro commit de hoje (`git rev-parse <primeiro>^`). Se o primeiro
    commit de hoje for o primeiro do repositório, use a árvore vazia como base.
  - Inclua também as mudanças ainda não commitadas (`git status --short`).
- Com argumento: interprete o escopo (`semana` = `--since="7 days ago"`, um intervalo
  git, ou uma pasta). Se não estiver claro, pergunte.
- Se não houver nada no escopo, avise e pergunte qual escopo usar.
- Descubra as specs relacionadas (`specs/*/` modificadas no intervalo ou citadas em
  `estado.md`).

Mostre o escopo em uma linha (ex.: "5 commits de hoje, base abc123, + 2 arquivos não
commitados") e siga.

## 2. Chamar o agente

Use a ferramenta Agent com `subagent_type: "analista"`. **Não use fork**: o agente
precisa começar do zero. O prompt deve conter **apenas**:

```
Repositório: <caminho absoluto>
Intervalo: <base>..HEAD   (commits: <lista de hashes e títulos>)
Mudanças não commitadas: sim/não
Specs relacionadas: <caminhos de spec.md, plano.md, tarefas.md>
Convenções do projeto: <caminho de .claude/memoria/preferencias.md e projeto.md>
Data: <hoje>
```

Não inclua resumo da conversa, intenções, o que você acha que está certo ou errado,
nem dicas do que procurar.

## 3. Depois que o agente responder

1. Salve o relatório completo em `.claude/analises/AAAA-MM-DD.md` (se já existir,
   use `AAAA-MM-DD-2.md`, `-3`...).
2. Mostre um resumo: quantidade de achados por gravidade e a lista dos críticos e
   importantes com `arquivo:linha`.
3. Se você discordar de algum achado (por saber algo da conversa que o agente não
   sabia), diga isso **separadamente**, sem alterar o relatório.
4. Pergunte quais achados o usuário quer corrigir. **Não corrija nada sozinho.**
5. Correções seguem o fluxo normal: um passo por correção, verificação, commit com
   aprovação.
6. Registre a análise em `diario.md` (data, escopo, nº de achados, o que foi decidido).
