---
description: Mostrar e revisar a memória do projeto
argument-hint: "[arquivo: projeto | preferencias | decisoes | estado | diario]"
---

Arquivo pedido (pode estar vazio): $ARGUMENTS

1. Se `.claude/memoria/` não existe, avise e sugira `/iniciar`.
2. Sem argumento: mostre um resumo curto de cada arquivo da memória (projeto,
   preferências, últimas 5 decisões, estado atual, últimas 5 entradas do diário).
3. Com argumento: mostre o arquivo pedido inteiro.
4. Pergunte se algo está desatualizado, errado ou faltando. Aplique as correções que o
   usuário pedir, mostrando o que mudou.
