---
description: Propor e fazer um commit agora, com aprovação do usuário
argument-hint: "[observação sobre o commit]"
---

Siga a seção 4 do manual (`~/.claude/manual-claude/MANUAL.md`).
Observação do usuário (pode estar vazia): $ARGUMENTS

1. Rode `git status` e `git diff` (e `git diff --staged`).
2. Se houver arquivos suspeitos (`.env`, chaves, credenciais, arquivos grandes,
   builds), aponte e pergunte o que fazer. Não inclua por padrão.
3. Se as mudanças misturam assuntos diferentes, proponha separar em mais de um commit
   e pergunte.
4. Para cada commit proposto, mostre a lista de arquivos e a mensagem, seguindo o
   estilo de `preferencias.md` (se não houver estilo definido, pergunte e salve).
5. Espere aprovação. Aceite edições na mensagem e na lista de arquivos.
6. Faça o commit com `git add <arquivos específicos>` e `git commit`. Nunca use
   `--no-verify` e nunca adicione `Co-Authored-By` nem atribuição ao Claude.
   Se um hook falhar, mostre o erro e pergunte como seguir.
7. Pergunte se quer dar push agora.
8. Registre o commit em `diario.md` e atualize `estado.md`.
