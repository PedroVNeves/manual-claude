---
description: Nova tarefa pelo fluxo SDD (entender, especificar, planejar, implementar passo a passo)
argument-hint: "<descrição da tarefa>"
---

Siga o manual (`~/.claude/manual-claude/MANUAL.md`), seção 3 (SDD) e seção 4 (git).
Tarefa descrita pelo usuário: $ARGUMENTS

Se você chegou aqui pela entrada automática (seção 3 do manual), a tarefa é o pedido
que o usuário fez na conversa, e não o `$ARGUMENTS` acima.
Se a descrição estiver vazia, pergunte qual é a tarefa.
Se o projeto não tem `.claude/memoria/`, sugira rodar `/iniciar` primeiro.
Se `estado.md` mostra uma tarefa em andamento, pergunte se é para continuar aquela ou
começar esta nova.

## Fase 1 - Entender 🔒

1. Leia a memória do projeto e as specs relacionadas que já existem em `specs/`.
2. Investigue o código que a tarefa toca, sem alterar nada.
3. Pergunte (rodadas de até 4) até não sobrar dúvida:
   - Qual o **objetivo** da tarefa? Por que agora? Que problema resolve?
   - Quem usa e como? Qual o fluxo esperado?
   - O que é **pronto**? Como saberemos que deu certo?
   - O que está **fora** do escopo?
   - Casos de borda, erros, dados, permissões, performance que importam.
   - Tem documento, print, protótipo ou referência?
   - Se mexe com design: taste, awesome skill ou nenhuma? (só se ainda não estiver em
     `preferencias.md`; ver seção 6 do manual)
4. Escreva um resumo do entendimento e peça confirmação.

## Fase 2 - Especificar 🔒

1. Descubra o próximo número livre em `specs/` (`001`, `002`...) e crie
   `specs/NNN-nome-curto/spec.md` a partir de `~/.claude/manual-claude/templates/spec.md`.
2. A spec fala de **o quê** e **por quê**, nunca de como implementar.
3. Todo critério de aceite deve ser verificável.
4. Liste em "Dúvidas em aberto" o que ainda não está claro e pergunte.
5. Mostre a spec e peça aprovação. Ajuste até aprovar.

## Fase 3 - Planejar 🔒

1. Crie `plano.md` a partir do modelo: abordagem, arquivos que mudam, modelo de dados,
   dependências novas, riscos, estratégia de teste.
2. Se houver mais de um caminho razoável, apresente as opções com prós e contras e
   deixe o usuário escolher. Registre a escolha em `decisoes.md`.
3. Peça aprovação.

## Fase 4 - Quebrar em passos 🔒

1. Crie `tarefas.md` a partir do modelo. Cada passo é pequeno, testável e vira
   **um commit**. Para cada passo, já sugira a mensagem de commit.
2. Peça aprovação da lista e da ordem.
3. Pergunte sobre branch, se a preferência não estiver definida.
4. Atualize `estado.md` com a tarefa em andamento.

## Fase 5 - Implementar, passo a passo

Para cada passo:

1. Diga qual passo vai fazer.
2. Implemente **só** esse passo.
3. **Analise o que fez**: releia o diff inteiro, rode testes/lint/typecheck/build que o
   projeto tiver, confira contra a spec e o plano. Corrija problemas antes de mostrar.
4. Mostre: o que mudou (arquivos e resumo), resultado das verificações (com a saída
   real se algo falhou) e qualquer desvio do plano.
5. Proponha o commit: arquivos que entram + mensagem. **Espere aprovação.** Aceite
   edição da mensagem. Sem `Co-Authored-By` nem atribuição.
6. Depois do commit: marque o passo em `tarefas.md`, atualize `estado.md` e
   `diario.md`, registre decisões novas em `decisoes.md` e preferências novas em
   `preferencias.md`.
7. Pergunte sobre push (agora / depois) e se segue para o próximo passo.

Se algo da spec ou do plano estiver errado no meio do caminho: pare, explique, proponha
a mudança no documento e espere aprovação.

## Fase 6 - Fechar

1. Confira cada critério de aceite da spec, um por um, dizendo como verificou.
2. Marque a spec como concluída (campo Status).
3. Atualize a memória (`estado.md` sem tarefa em andamento, `diario.md`, `projeto.md`
   se o projeto mudou).
4. Sugira rodar `/analisar` para uma revisão independente.
