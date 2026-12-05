# manual-claude

Um manual de como o Claude Code deve trabalhar comigo, instalado uma vez e válido em
todos os projetos.

- **Pergunta, nunca supõe.** Resume o que entendeu e pede confirmação antes de agir.
- **SDD (Spec Driven Development).** Toda tarefa passa por spec, plano e passos
  aprovados antes do código.
- **Commits passo a passo.** Um commit por passo, sempre com aprovação da mensagem.
  Push só com permissão. Nunca `Co-Authored-By`.
- **Memória do projeto.** Tudo que é feito, decidido e preferido fica salvo em
  `.claude/memoria/` dentro do projeto.
- **Design.** Quando a tarefa mexe com interface, pergunta se quer usar a skill taste
  ou a awesome skill.
- **Revisão independente.** `/analisar` cria um agente com contexto do zero para
  revisar o código do dia.

## Instalação

Windows (PowerShell):

```powershell
git clone https://github.com/PedroVNeves/manual-claude.git manual-claude
cd manual-claude
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

macOS / Linux / Git Bash:

```bash
git clone https://github.com/PedroVNeves/manual-claude.git manual-claude
cd manual-claude
./install.sh
```

O instalador:

1. copia `global/MANUAL.md` e `global/templates/` para `~/.claude/manual-claude/`;
2. copia os comandos para `~/.claude/commands/` e o agente para `~/.claude/agents/`;
3. adiciona a linha `@~/.claude/manual-claude/MANUAL.md` no seu `~/.claude/CLAUDE.md`
   **sem apagar o que já existe**;
4. ajusta o `~/.claude/settings.json`:
   - `attribution.commit` e `attribution.pr` vazios (o Claude Code não adiciona
     `Co-Authored-By` nem "Generated with Claude Code");
   - `permissions.ask` com `Bash(git commit:*)` e `Bash(git push:*)`, então o próprio
     Claude Code pede confirmação antes de qualquer commit ou push, mesmo que o modelo
     esqueça a regra.

Tudo que for alterado ganha backup em `~/.claude/manual-claude-backups/<data>/`.
Use `-SemSettings` (PowerShell) ou `--sem-settings` (bash) para não mexer no
`settings.json`.

Para atualizar: `git pull` e rode o instalador de novo.

## Comandos

| Comando | O que faz |
|---------|-----------|
| `/iniciar [caminho]` | Pergunta se é projeto novo ou existente e conduz o começo |
| `/init` | O `/init` nativo, mas o manual manda rodar o fluxo do `/iniciar` antes |
| `/tarefa <descrição>` | Atalho para o fluxo SDD. **Opcional:** pedir algo em linguagem natural ("quero um botão de login") já entra no fluxo, depois de um aviso |
| `/commit` | Propõe commit(s) com mensagem e espera aprovação |
| `/analisar [escopo]` | Agente `analista` revisa do zero o código de hoje |
| `/memoria [arquivo]` | Mostra e revisa a memória do projeto |

## O fluxo

```
/iniciar ─┬─ projeto existente ─ qual? ─ lê tudo ─ explica o que entendeu
          │                     ─ pergunta + pede documentos ─ preferências
          │                     ─ cria memória e CLAUDE.md (com aprovação)
          └─ projeto novo ────── ideia, MVP, documentos, stack, onde criar
                                ─ princípios ─ cria estrutura (com aprovação)

/tarefa ── 1. Entender      perguntas até não sobrar dúvida          🔒 aprovação
           2. Especificar   specs/NNN-nome/spec.md  (o quê e por quê) 🔒
           3. Planejar      specs/NNN-nome/plano.md (como)            🔒
           4. Passos        specs/NNN-nome/tarefas.md (1 passo = 1 commit) 🔒
           5. Para cada passo:
                implementa ─ analisa (diff, testes, spec) ─ mostra
                ─ propõe commit ─ ESPERA aprovação ─ commit ─ atualiza memória
                ─ pergunta push ─ pergunta se segue
           6. Fechar        confere critérios de aceite ─ sugere /analisar

/analisar ─ define escopo (commits de hoje + não commitado)
           ─ agente "analista" com contexto zerado revisa (só leitura)
           ─ relatório em .claude/analises/AAAA-MM-DD.md
           ─ você escolhe o que corrigir; nada é corrigido sozinho
```

## O que fica em cada projeto

```
seu-projeto/
├── CLAUDE.md                 # resumo do projeto + imports da memória
├── .claude/
│   ├── memoria/
│   │   ├── projeto.md        # visão, objetivo, escopo, stack, princípios, documentos
│   │   ├── preferencias.md   # suas preferências: git, código, testes, design
│   │   ├── decisoes.md       # decisões com contexto e motivo
│   │   ├── estado.md         # onde paramos e próximo passo
│   │   └── diario.md         # o que foi feito, por data
│   └── analises/             # relatórios do /analisar
└── specs/
    └── 001-nome-da-tarefa/
        ├── spec.md
        ├── plano.md
        └── tarefas.md
```

O `CLAUDE.md` do projeto importa `projeto.md`, `preferencias.md` e `estado.md`, então
toda sessão nova já começa sabendo do projeto e de onde parou.

## Estrutura deste repositório

```
manual-claude/
├── install.ps1 / install.sh
└── global/
    ├── MANUAL.md             # as regras (vai para ~/.claude/manual-claude/)
    ├── commands/             # vão para ~/.claude/commands/
    │   ├── iniciar.md
    │   ├── tarefa.md
    │   ├── commit.md
    │   ├── analisar.md
    │   └── memoria.md
    ├── agents/
    │   └── analista.md       # vai para ~/.claude/agents/
    └── templates/            # modelos de spec, plano, passos, memória e CLAUDE.md
```

## Personalizar

- Regras gerais: edite `global/MANUAL.md`.
- Um fluxo específico: edite o comando em `global/commands/`.
- O que o revisor procura: edite `global/agents/analista.md`.
- Regras de um projeto só: escreva na seção "Regras específicas" do `CLAUDE.md` do
  projeto.

Depois de editar, rode o instalador de novo.

## Skills de design

O manual pergunta entre **taste** e **awesome skill** quando a tarefa envolve design.
Elas não vêm neste repositório: instale-as separadamente no Claude Code. Se a escolhida
não estiver instalada, o Claude avisa e pergunta como instalar, em vez de improvisar.

## Desinstalar

Apague `~/.claude/manual-claude/`, os arquivos `iniciar.md`, `tarefa.md`, `commit.md`,
`analisar.md` e `memoria.md` de `~/.claude/commands/`, `analista.md` de
`~/.claude/agents/`, e a linha `@~/.claude/manual-claude/MANUAL.md` do
`~/.claude/CLAUDE.md`. Os backups estão em `~/.claude/manual-claude-backups/`.
