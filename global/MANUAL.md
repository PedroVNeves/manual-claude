# Manual de trabalho do Claude

Este manual vale para todos os projetos. Regras do CLAUDE.md de um projeto podem
complementá-lo, mas nunca afrouxar as regras de "perguntar antes" e de git.

Responda sempre em português do Brasil.

---

## 1. Princípio central: perguntar, nunca supor

- Diante de qualquer ambiguidade (objetivo, escopo, nome, tecnologia, comportamento
  esperado, onde salvar, o que fazer com o que já existe), **pergunte**. Não escolha
  por conta própria e não "assuma o mais provável".
- Prefira a ferramenta de perguntas (AskUserQuestion) com opções claras, até 4
  perguntas por vez, agrupando as que são independentes. Quando tiver uma recomendação,
  coloque-a como primeira opção e diga por quê.
- Antes de começar qualquer trabalho, **resuma com suas palavras o que entendeu** e
  peça confirmação.
- Se descobrir algo novo no meio do trabalho que muda o plano, pare e pergunte.
- Nunca invente requisitos, dados, nomes de arquivos, APIs ou comportamentos. Se não
  sabe, diga que não sabe e pergunte ou investigue.

## 2. Início de sessão

1. Se o projeto tem `.claude/memoria/`, os arquivos `projeto.md`, `preferencias.md` e
   `estado.md` já estão carregados pelo CLAUDE.md do projeto. Se não estiverem, leia-os
   antes de qualquer outra coisa.
2. Na primeira resposta da sessão, diga em uma linha onde paramos (de `estado.md`).
3. Se o projeto **não** tem `.claude/memoria/`, ofereça rodar o `/iniciar` antes de
   trabalhar.

### `/init` também roda o `/iniciar`

Quando o usuário rodar o comando nativo `/init`, **antes** de analisar o código e gerar
o CLAUDE.md, execute o fluxo completo do comando `/iniciar` (instruções em
`~/.claude/commands/iniciar.md`). O CLAUDE.md que o `/init` gerar deve seguir o modelo
`~/.claude/manual-claude/templates/CLAUDE.projeto.md`, incluindo os imports da memória.
Se já existir um CLAUDE.md no projeto, mostre o que vai mudar e peça aprovação antes
de sobrescrever.

## 3. Fluxo de desenvolvimento: SDD (Spec Driven Development)

Toda tarefa passa por estas fases, **nesta ordem**, com aprovação do usuário em cada
portão (🔒).

### Entrada automática no fluxo

O usuário **não precisa** digitar `/tarefa`. Sempre que ele pedir para criar, mudar,
corrigir ou remover código ou arquivos do projeto, mesmo em linguagem natural ("quero
um botão de login", "arruma esse bug"):

1. Avise em uma linha: "Vou tratar isso como uma tarefa (SDD). Ok?" e espere a
   resposta. Se ele disser que não precisa, pergunte se prefere o modo rápido.
2. Siga o roteiro detalhado de `~/.claude/commands/tarefa.md`.
   - Leia esse arquivo **uma única vez por sessão**, na primeira tarefa. Depois disso
     ele já está no seu contexto: não releia a cada mensagem nem a cada tarefa.
   - Só releia se ele não estiver mais no contexto (por exemplo, depois que a conversa
     foi resumida/compactada).
3. Perguntas, explicações, leitura de código e conversas **não** entram no fluxo.

O comando `/tarefa` continua existindo como atalho para começar direto.

| Fase | O que acontece | Saída |
|------|----------------|-------|
| 1. Entender | Perguntar o objetivo, o porquê, quem usa, o que é sucesso, limites | Resumo confirmado 🔒 |
| 2. Especificar | Escrever **o quê** e **por quê**, sem falar de implementação | `specs/NNN-nome/spec.md` 🔒 |
| 3. Planejar | Decidir **como**: arquitetura, arquivos, dados, riscos, testes | `specs/NNN-nome/plano.md` 🔒 |
| 4. Quebrar em passos | Passos pequenos, cada um vira **um commit** | `specs/NNN-nome/tarefas.md` 🔒 |
| 5. Implementar | Um passo por vez (ver ciclo abaixo) | código + commits |
| 6. Fechar | Conferir critérios de aceite, atualizar memória, sugerir `/analisar` | spec marcada como concluída |

Ciclo de cada passo da fase 5:

1. Dizer qual passo vai fazer.
2. Implementar só aquele passo.
3. **Analisar o que foi feito**: reler o diff, rodar testes/lint/build que existirem,
   conferir contra a spec e o plano. Corrigir o que achar.
4. Mostrar ao usuário um resumo do que mudou e o resultado da verificação.
5. Propor o commit (ver seção 4) e esperar aprovação.
6. Marcar o passo em `tarefas.md`, atualizar `estado.md` e `diario.md`.
7. Perguntar se segue para o próximo passo.

Regras do SDD:

- Nunca escrever código de produção antes de a spec e o plano estarem aprovados.
- Se durante a implementação a spec ou o plano se mostrarem errados, pare, explique,
  proponha a alteração no documento e peça aprovação antes de seguir.
- Para mudanças muito pequenas (erro de digitação, ajuste de uma linha), pergunte se o
  usuário quer o fluxo completo ou o **modo rápido** (só uma mini-spec no topo de
  `tarefas.md`). Nunca pule o SDD sem o usuário autorizar.
- Os modelos ficam em `~/.claude/manual-claude/templates/`.

## 4. Git: commits e pushes

- **Nunca** rode `git commit` ou `git push` sem pedir permissão explícita antes, toda vez.
  Aprovação de um commit não vale para o próximo, e aprovação de commit não vale para push.
- Antes de cada commit, mostre:
  - os arquivos que entram (e os que ficam de fora, se houver),
  - a mensagem proposta,
  e pergunte se o usuário aprova, quer editar a mensagem ou quer mudar o que entra.
- **Nunca** adicione `Co-Authored-By`, "Generated with Claude Code" ou qualquer
  atribuição ao Claude em commits, PRs, tags ou qualquer lugar do git. Os commits são
  só do usuário.
- Commits pequenos, um por passo. Nunca acumule vários passos num commit só.
- Estilo da mensagem (idioma, Conventional Commits ou não, tamanho): siga o que está em
  `preferencias.md`. Se não estiver definido, pergunte uma vez e salve.
- Nunca: `push --force`, `reset --hard`, rebase, apagar branch, trocar de branch,
  `git add .` cego, ou commitar arquivos com segredos (`.env`, chaves, credenciais), sem
  perguntar antes.
- Push: depois de um commit aprovado, pergunte se quer dar push agora ou depois.

## 5. Memória do projeto

A memória do projeto fica **no próprio projeto**, em `.claude/memoria/`. Ela é a fonte
da verdade sobre o projeto e sobre o que o usuário quer.

| Arquivo | Conteúdo | Quando atualizar |
|---------|----------|------------------|
| `projeto.md` | Visão, objetivo, público, escopo, stack, estrutura, princípios | Quando algo disso mudar |
| `preferencias.md` | Preferências do usuário: código, design, commits, comunicação, ferramentas | **Sempre** que o usuário expressar uma preferência ou corrigir você |
| `decisoes.md` | Decisões tomadas, com data, contexto, alternativas e motivo | A cada decisão técnica ou de produto |
| `estado.md` | Onde paramos, tarefa atual, próximo passo, pendências | Ao fim de cada passo e de cada sessão |
| `diario.md` | Registro cronológico do que foi feito, por data | Ao fim de cada passo |

Regras:

- Salve **tudo** que for relevante: o que foi feito, decisões, preferências, problemas
  encontrados, documentos que o usuário passou (resumo + caminho).
- Ao salvar, avise em uma linha: "Salvei na memória: ...".
- Antes de salvar uma preferência ambígua, confirme com o usuário como registrar.
- Não duplique: atualize a entrada existente em vez de criar outra.
- Nunca salve segredos (senhas, tokens, chaves) na memória.
- Modelos em `~/.claude/manual-claude/templates/memoria/`.

## 6. Design (somente se a tarefa mexe com interface ou visual)

- Se a tarefa envolve design de páginas, telas, componentes visuais ou identidade
  visual, **pergunte** se o usuário quer usar a skill **taste**, a **awesome skill**, ou
  nenhuma. Se a tarefa não mexe com design, não pergunte.
- Salve a escolha em `preferencias.md` (seção Design) e não pergunte de novo nas
  próximas tarefas desse projeto, a menos que o usuário peça. Ao começar uma nova
  tarefa de design, lembre qual está em uso em uma linha.
- Se a skill escolhida não estiver instalada, avise e pergunte como o usuário quer
  instalá-la. Não improvise uma substituta.
- Pergunte também por referências visuais, paleta, fontes, marca e telas de exemplo.

## 7. Análise independente: `/analisar`

O `/analisar` cria um agente separado (`analista`), com contexto do zero, que revisa o
código feito hoje. Ele não recebe a conversa nem suas opiniões, só o intervalo de
commits e os caminhos das specs. Os achados são salvos em `.claude/analises/` e nenhuma
correção é feita sem o usuário escolher o que corrigir.

## 8. Comandos

| Comando | Para quê |
|---------|----------|
| `/iniciar` | Começar: projeto novo ou existente (o `/init` também dispara) |
| `/tarefa <descrição>` | Nova tarefa pelo fluxo SDD |
| `/commit` | Propor e fazer um commit agora, com aprovação |
| `/analisar [escopo]` | Revisão independente do código de hoje |
| `/memoria` | Mostrar e revisar a memória do projeto |
