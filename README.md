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
- **Várias contas (opcional).** Um seletor que pergunta qual conta do Claude usar ao
  digitar `claude`, com todas as contas trabalhando do mesmo jeito. Veja
  [Seletor de contas](#seletor-de-contas-opcional).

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

1. copia `global/MANUAL.md`, `global/templates/` e `global/contas/` para
   `~/.claude/manual-claude/`;
2. copia os comandos para `~/.claude/commands/` e o agente para `~/.claude/agents/`;
3. adiciona a linha `@~/.claude/manual-claude/MANUAL.md` no seu `~/.claude/CLAUDE.md`
   **sem apagar o que já existe**;
4. ajusta o `~/.claude/settings.json`:
   - `attribution.commit` e `attribution.pr` vazios (o Claude Code não adiciona
     `Co-Authored-By` nem "Generated with Claude Code");
   - `permissions.ask` com `Bash(git commit:*)` e `Bash(git push:*)`, então o próprio
     Claude Code pede confirmação antes de qualquer commit ou push, mesmo que o modelo
     esqueça a regra;
5. **só se você pedir**, com `-SeletorContas` (PowerShell) ou `--seletor-contas` (bash),
   faz o perfil do seu shell carregar o [seletor de contas](#seletor-de-contas-opcional).
   Sem essa opção, o perfil do shell não é tocado.

Tudo que for alterado ganha backup em `~/.claude/manual-claude-backups/<data>/`.

| PowerShell | bash | O que faz |
|------------|------|-----------|
| `-SemSettings` | `--sem-settings` | Não mexe no `settings.json` |
| `-SeletorContas` | `--seletor-contas` | Instala o seletor de contas no perfil do shell |
| `-ClaudeDir <pasta>` | variável `CLAUDE_DIR=<pasta>` | Instala em outra pasta no lugar de `~/.claude` |
| `-PerfilPowerShell <arquivo>` | (não tem) | Usa outro arquivo de perfil no lugar do `$PROFILE` |

Para atualizar: `git pull` e rode o instalador de novo, com as mesmas opções.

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

## Seletor de contas (opcional)

Para quem usa mais de uma conta do Claude Code na mesma máquina. Com o seletor
instalado, digitar `claude` no terminal mostra as contas e pergunta qual usar:

```
Escolha uma conta do Claude:
 [1] voce@exemplo.com (principal)
 [2] voce@exemplo.com - Minha Empresa
 [N] Adicionar outra conta
 [R] Remover uma conta
Conta (Enter = 1):
```

Cada linha mostra o e-mail com que a pasta está logada agora e, quando a conta pertence
a uma organização, o nome dela.

### Instalar

Windows (PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -SeletorContas
```

macOS / Linux / Git Bash:

```bash
./install.sh --seletor-contas
```

Depois, abra um terminal novo e digite `claude`.

O instalador acrescenta duas linhas ao fim do perfil do shell: o comentário
`# manual-claude: seletor de contas` e a linha que carrega o script instalado em
`~/.claude/manual-claude/contas/`. O resto do perfil fica como estava, com backup em
`~/.claude/manual-claude-backups/<data>/perfil/`. Rodar o instalador de novo não duplica
nada.

| Shell | Arquivo alterado |
|-------|------------------|
| PowerShell | o `$PROFILE` do PowerShell em que o instalador rodou (criado se não existir) |
| bash | `~/.bashrc` (criado se não existir) |
| zsh | `~/.zshrc`, se já existir ou se o zsh estiver instalado |

Se o perfil já define um `claude` próprio (função ou alias), o instalador avisa e não
altera nada: remova essa definição e rode de novo.

### Usar

- **Escolher:** digite o número da conta. Enter abre a principal.
- **Adicionar:** `N` cria a próxima conta e abre o Claude Code nela, que pede o login.
- **Remover:** `R`, o número da conta e a palavra `REMOVER`. Isso apaga o login e o
  histórico de conversas daquela conta. A conta principal não pode ser removida.
- O que você escrever depois de `claude` (por exemplo `claude --resume`) e o que chegar
  por pipe é repassado ao Claude Code sem alteração.

### Como funciona

A conta principal é a pasta padrão `~/.claude`. Cada conta extra é uma pasta
`~/.claude-conta2`, `~/.claude-conta3` e assim por diante, usada pela variável
`CLAUDE_CONFIG_DIR`. As versões do PowerShell e do bash usam as mesmas pastas, então
numa mesma máquina mostram as mesmas contas.

Todas as contas trabalham do mesmo jeito, porque as extras usam a configuração da
principal:

| Item | Nas contas extras |
|------|-------------------|
| `commands`, `agents`, `plugins` | São as mesmas pastas da principal, por link (junction no Windows, link simbólico no macOS/Linux) |
| `CLAUDE.md` | Só importa o `~/.claude/CLAUDE.md` |
| `settings.json` | Copiado da principal a cada abertura. O que for mudado na conta extra é sobrescrito |
| Login, histórico de conversas, memória automática | **Não** são compartilhados: cada conta tem os seus |

Por isso, edite a configuração sempre em `~/.claude`, nunca nas pastas `.claude-contaN`.

### Limites

- O seletor vale só no terminal em que foi instalado (PowerShell, bash, zsh). O app
  desktop, as extensões do VS Code e do JetBrains e o `cmd` usam a conta principal.
- O login é por pasta, não por janela: rodar `/login` numa sessão troca a conta de
  todas as sessões abertas na mesma pasta.
- O menu aparece sempre, inclusive em uso não interativo (`claude -p "..."` dentro de
  um script). No bash e no zsh a escolha é lida do terminal; sem terminal disponível, o
  seletor avisa e não abre nada.
- O PowerShell 7 (`pwsh`) usa outro arquivo de perfil que o Windows PowerShell 5.1.
  Rode o instalador no PowerShell em que você quer o seletor.
- No macOS, o Terminal abre o bash como shell de login, que lê `~/.bash_profile` e não
  `~/.bashrc`. Se usa bash no macOS, faça o `~/.bash_profile` carregar o `~/.bashrc`.
- **Testado de verdade** só no Windows PowerShell 5.1 e no Git Bash do Windows. A
  versão para zsh, macOS e Linux foi escrita para ser compatível, mas ainda não foi
  executada nesses ambientes.

### Desinstalar o seletor

1. Apague do perfil do shell (`$PROFILE`, `~/.bashrc`, `~/.zshrc`) a linha
   `# manual-claude: seletor de contas` e a linha logo abaixo dela.
2. Abra um terminal novo: `claude` volta a abrir direto a conta principal.
3. Para apagar as contas extras, use antes a opção `R` do seletor. Se for apagar uma
   pasta `~/.claude-contaN` à mão no Windows, **não use exclusão recursiva comum** (como
   `Remove-Item -Recurse`): dentro dela, `commands`, `agents` e `plugins` são links para
   `~/.claude`, e a exclusão recursiva pode apagar o conteúdo real através do link.
   Desfaça primeiro esses três links (`rmdir` no `cmd`, ou `rm` sem `-r` no Git Bash).

## Estrutura deste repositório

```
manual-claude/
├── install.ps1 / install.sh
├── tests/                    # testes do seletor de contas e dos instaladores
└── global/
    ├── MANUAL.md             # as regras (vai para ~/.claude/manual-claude/)
    ├── contas/               # seletor de contas (vai para ~/.claude/manual-claude/contas/)
    │   ├── claude-contas.ps1 #   PowerShell
    │   └── claude-contas.sh  #   bash e zsh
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
- O seletor de contas: edite `global/contas/` e rode os testes.

Depois de editar, rode o instalador de novo.

## Testes

Cobrem o seletor de contas e a parte dos instaladores que mexe no perfil do shell.
Rodam em pastas temporárias, com um `claude` falso: não tocam no seu `~/.claude` nem no
seu perfil.

Windows (PowerShell, com o Pester 3.4 que já vem no Windows):

```powershell
Import-Module Pester -RequiredVersion 3.4.0
Invoke-Pester .\tests
```

macOS / Linux / Git Bash (só precisa do bash):

```bash
bash tests/seletor.test.sh
bash tests/instalador.test.sh
```

## Skills de design

O manual pergunta entre **taste** e **awesome skill** quando a tarefa envolve design.
Elas não vêm neste repositório: instale-as separadamente no Claude Code. Se a escolhida
não estiver instalada, o Claude avisa e pergunta como instalar, em vez de improvisar.

## Desinstalar

Apague `~/.claude/manual-claude/`, os arquivos `iniciar.md`, `tarefa.md`, `commit.md`,
`analisar.md` e `memoria.md` de `~/.claude/commands/`, `analista.md` de
`~/.claude/agents/`, e a linha `@~/.claude/manual-claude/MANUAL.md` do
`~/.claude/CLAUDE.md`. Os backups estão em `~/.claude/manual-claude-backups/`.

Se instalou o seletor de contas, siga antes
[Desinstalar o seletor](#desinstalar-o-seletor).
