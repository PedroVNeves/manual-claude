#!/usr/bin/env bash
# Testes do seletor de contas para bash e zsh (global/contas/claude-contas.sh).
# Uso: bash tests/seletor.test.sh
# Sem dependencias: usa so o bash. Tudo roda numa pasta temporaria (CLAUDE_CONTAS_HOME),
# com um "claude" falso no PATH e as respostas do menu vindas de um arquivo
# (CLAUDE_CONTAS_TTY). O ~/.claude real nunca e tocado.
set -u

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
SELETOR="$RAIZ/global/contas/claude-contas.sh"
TMP="$(mktemp -d)"
PASSOU=0
FALHOU=0
PULADOS=0

eh_windows() { case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) return 0 ;; *) return 1 ;; esac; }

# Como o seletor entrega a pasta ao Claude: caminho do Windows no Git Bash.
caminho() { if eh_windows; then cygpath -w "$1"; else printf '%s' "$1"; fi; }

falha() { printf '      %s\n' "$*"; exit 1; }
pular() { printf '%s' "$*"; exit 77; }
igual() { [ "$1" = "$2" ] || falha "esperado: [$2]  recebido: [$1]"; }
contem() { case "$1" in *"$2"*) ;; *) falha "nao contem [$2]: $1" ;; esac; }
nao_contem() { case "$1" in *"$2"*) falha "nao devia conter [$2]: $1" ;; *) ;; esac; }
existe() { [ -e "$1" ] || falha "nao existe: $1"; }
nao_existe() { { [ ! -e "$1" ] && [ ! -L "$1" ]; } || falha "ainda existe: $1"; }
vezes() { printf '%s' "$1" | grep -o -- "$2" | wc -l | tr -d ' '; }

# Monta uma base falsa: conta principal com commands/agents/plugins, settings e login.
nova_base() {
    BASE="$(mktemp -d "$TMP/base.XXXXXX")"
    for pasta in commands agents plugins; do
        mkdir -p "$BASE/.claude/$pasta"
        printf 'conteudo de %s\n' "$pasta" > "$BASE/.claude/$pasta/item.md"
    done
    printf '{ "teste": true }\n' > "$BASE/.claude/settings.json"
    printf '# instrucoes\n' > "$BASE/.claude/CLAUDE.md"
    printf '{ "oauthAccount": { "emailAddress": "principal@exemplo.com" } }\n' > "$BASE/.claude.json"

    # "claude" falso: registra a pasta de configuracao, os argumentos e, se pedido, a entrada.
    mkdir -p "$BASE/bin"
    cat > "$BASE/bin/claude" <<'FALSO'
#!/usr/bin/env bash
printf 'CONFIG=[%s] ARGS=[%s]\n' "${CLAUDE_CONFIG_DIR:-}" "$*" >> "$CLAUDE_TESTE_SAIDA"
if [ "${CLAUDE_TESTE_LER_ENTRADA:-}" = 1 ]; then printf 'ENTRADA=[%s]\n' "$(cat)" >> "$CLAUDE_TESTE_SAIDA"; fi
FALSO
    chmod +x "$BASE/bin/claude"

    export CLAUDE_CONTAS_HOME="$BASE"
    export CLAUDE_TESTE_SAIDA="$BASE/chamadas.txt"
    export CLAUDE_CONTAS_TTY="$BASE/respostas.txt"
    export PATH="$BASE/bin:$PATH"
    unset CLAUDE_CONFIG_DIR CLAUDE_TESTE_LER_ENTRADA
    : > "$CLAUDE_CONTAS_TTY"
    # shellcheck disable=SC1090
    . "$SELETOR"
}

nova_conta() { # numero [email] [organizacao]
    local org=''
    mkdir -p "$BASE/.claude-conta$1"
    if [ -n "${3:-}" ]; then org=", \"organizationName\": \"$3\""; fi
    if [ -n "${2:-}" ]; then
        printf '{ "oauthAccount": { "emailAddress": "%s"%s } }\n' "$2" "$org" > "$BASE/.claude-conta$1/.claude.json"
    fi
}

# .claude.json no formato real: o historico de contas (knownAccounts) vem antes do login
# atual (oauthAccount), em varias linhas. $1 = arquivo, $2 = valor de oauthAccount.
login_com_historico() {
    cat > "$1" <<JSON
{
  "knownAccounts": {
    "uuid-antigo": {
      "emailAddress": "antiga@exemplo.com",
      "organizations": { "org-antiga": "Organizacao Antiga" }
    }
  },
  "oauthAccount": $2
}
JSON
}

respostas() { printf '%s\n' "$@" > "$CLAUDE_CONTAS_TTY"; }
chamadas() { cat "$CLAUDE_TESTE_SAIDA" 2>/dev/null; }

# Cada teste roda num subshell: o que o seletor exporta nao vaza para o proximo.
teste() {
    local nome="$1" funcao="$2" saida rc
    saida="$( ( nova_base; "$funcao" ) 2>&1 )"
    rc=$?
    if [ "$rc" -eq 0 ]; then
        PASSOU=$((PASSOU + 1)); printf ' [+] %s\n' "$nome"
    elif [ "$rc" -eq 77 ]; then
        PULADOS=$((PULADOS + 1)); printf ' [ ] %s (pulado: %s)\n' "$nome" "$saida"
    else
        FALHOU=$((FALHOU + 1)); printf ' [-] %s\n%s\n' "$nome" "$saida"
    fi
}

t_lista() {
    nova_conta 2 segunda@exemplo.com
    respostas ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[1] principal@exemplo.com (principal)'
    contem "$saida" '[2] segunda@exemplo.com'
    contem "$saida" '[N] Adicionar outra conta'
    contem "$saida" '[R] Remover uma conta'
}

t_sem_login() {
    rm "$BASE/.claude.json"
    respostas ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[1] (sem login) (principal)'
    nao_contem "$saida" '[R]'
}

t_login_atual() {
    login_com_historico "$BASE/.claude.json" '{
    "accountUuid": "uuid-atual",
    "emailAddress": "atual@exemplo.com",
    "ccOnboardingFlags": {},
    "organizationName": "Equipe \"Exemplo\""
  }'
    respostas ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[1] atual@exemplo.com - Equipe "Exemplo" (principal)'
    nao_contem "$saida" 'antiga@exemplo.com'
}

t_so_historico() {
    login_com_historico "$BASE/.claude.json" 'null'
    respostas ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[1] (sem login) (principal)'
    nao_contem "$saida" 'antiga@exemplo.com'
}

t_organizacao_conta_extra() {
    nova_conta 2 segunda@exemplo.com 'Outra Equipe'
    respostas r 2 nao ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[2] segunda@exemplo.com - Outra Equipe'
    contem "$saida" 'conversas de: segunda@exemplo.com - Outra Equipe'
    existe "$BASE/.claude-conta2"
}

t_enter_principal() {
    nova_conta 2 segunda@exemplo.com
    export CLAUDE_CONFIG_DIR=/valor/antigo
    respostas ''
    claude 2>/dev/null
    igual "$(chamadas)" 'CONFIG=[] ARGS=[]'
    igual "${CLAUDE_CONFIG_DIR:-vazio}" 'vazio'
}

t_conta_extra() {
    nova_conta 2 segunda@exemplo.com
    respostas 2
    claude 2>/dev/null
    igual "$(chamadas)" "CONFIG=[$(caminho "$BASE/.claude-conta2")] ARGS=[]"
}

t_compartilha() {
    nova_conta 2 segunda@exemplo.com
    respostas 2
    claude 2>/dev/null
    local dir="$BASE/.claude-conta2" pasta
    for pasta in commands agents plugins; do
        [ -L "$dir/$pasta" ] || falha "$pasta nao e link"
        igual "$(cat "$dir/$pasta/item.md")" "conteudo de $pasta"
    done
    # Um arquivo novo na principal aparece na conta: e a mesma pasta, nao uma copia.
    printf 'novo\n' > "$BASE/.claude/commands/novo.md"
    existe "$dir/commands/novo.md"
    igual "$(cat "$dir/CLAUDE.md")" '@~/.claude/CLAUDE.md'
    igual "$(cat "$dir/settings.json")" '{ "teste": true }'
}

t_settings_atualizado() {
    nova_conta 2 segunda@exemplo.com
    printf '{ "antigo": true }\n' > "$BASE/.claude-conta2/settings.json"
    respostas 2
    claude 2>/dev/null
    igual "$(cat "$BASE/.claude-conta2/settings.json")" '{ "teste": true }'
}

t_sem_settings() {
    nova_conta 2 segunda@exemplo.com
    rm "$BASE/.claude/settings.json"
    respostas 2
    claude 2>/dev/null
    igual "$(chamadas)" "CONFIG=[$(caminho "$BASE/.claude-conta2")] ARGS=[]"
}

t_adicionar() {
    nova_conta 2 segunda@exemplo.com
    nova_conta 5 quinta@exemplo.com
    respostas n
    local saida; saida="$(claude 2>&1)"
    contem "$saida" 'Conta nova criada'
    existe "$BASE/.claude-conta6"
    igual "$(chamadas)" "CONFIG=[$(caminho "$BASE/.claude-conta6")] ARGS=[]"
}

t_primeira_extra() {
    respostas N
    claude 2>/dev/null
    existe "$BASE/.claude-conta2"
}

t_ordem_numerica() {
    nova_conta 10 decima@exemplo.com
    nova_conta 2 segunda@exemplo.com
    respostas 3
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[2] segunda@exemplo.com'
    contem "$saida" '[3] decima@exemplo.com'
    igual "$(chamadas)" "CONFIG=[$(caminho "$BASE/.claude-conta10")] ARGS=[]"
}

t_remover() {
    nova_conta 2 segunda@exemplo.com
    _claude_contas_sync "$BASE/.claude-conta2"
    printf 'conversa\n' > "$BASE/.claude-conta2/historico.txt"
    respostas r 2 REMOVER ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" 'Conta removida.'
    nao_existe "$BASE/.claude-conta2"
    local pasta
    for pasta in commands agents plugins; do
        igual "$(cat "$BASE/.claude/$pasta/item.md")" "conteudo de $pasta"
    done
    existe "$BASE/.claude/settings.json"
}

t_remover_cancelado() {
    nova_conta 2 segunda@exemplo.com
    respostas r 2 remover ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" 'Remocao cancelada.'
    existe "$BASE/.claude-conta2"
}

t_remover_principal() {
    nova_conta 2 segunda@exemplo.com
    respostas r 1 ''
    local saida; saida="$(claude 2>&1)"
    contem "$saida" 'A conta principal nao pode ser removida.'
    existe "$BASE/.claude"
    existe "$BASE/.claude-conta2"
}

t_remover_recusa_pasta_estranha() {
    mkdir -p "$BASE/outra-pasta"
    if _claude_contas_remover "$BASE/outra-pasta" 2>/dev/null; then falha 'removeu uma pasta que nao e de conta'; fi
    if _claude_contas_remover "$BASE/.claude" 2>/dev/null; then falha 'removeu a conta principal'; fi
    existe "$BASE/outra-pasta"
    existe "$BASE/.claude/commands/item.md"
}

t_opcao_invalida() {
    respostas x 9 r ''
    local saida; saida="$(claude 2>&1)"
    igual "$(vezes "$saida" 'Opcao invalida\.')" 3
    igual "$(vezes "$saida" 'Escolha uma conta do Claude:')" 4
    igual "$(chamadas | wc -l | tr -d ' ')" 1
}

t_sem_resposta() {
    : > "$CLAUDE_CONTAS_TTY"
    if claude 2>/dev/null; then falha 'devia falhar sem resposta'; fi
    igual "$(chamadas)" ''
}

t_argumentos() {
    respostas ''
    claude --resume 'duas palavras' -p 2>/dev/null
    igual "$(chamadas)" 'CONFIG=[] ARGS=[--resume duas palavras -p]'
}

t_entrada_por_pipe() {
    export CLAUDE_TESTE_LER_ENTRADA=1
    respostas ''
    printf 'texto do pipe' | claude -p 2>/dev/null
    contem "$(chamadas)" 'ARGS=[-p]'
    contem "$(chamadas)" 'ENTRADA=[texto do pipe]'
}

# Uma conta criada como o PowerShell cria (junctions) e vista e removida pelo bash.
t_conta_do_powershell() {
    eh_windows || pular 'so no Windows'
    local dir="$BASE/.claude-conta2" pasta
    nova_conta 2 segunda@exemplo.com
    for pasta in commands agents plugins; do
        powershell.exe -NoProfile -Command "New-Item -ItemType Junction -Path '$(cygpath -w "$dir/$pasta")' -Target '$(cygpath -w "$BASE/.claude/$pasta")' | Out-Null"
        [ -L "$dir/$pasta" ] || falha "junction nao criada: $pasta"
    done
    respostas 2
    local saida; saida="$(claude 2>&1)"
    contem "$saida" '[2] segunda@exemplo.com'
    igual "$(cat "$dir/commands/item.md")" 'conteudo de commands'
    respostas r 2 REMOVER ''
    claude 2>/dev/null
    nao_existe "$dir"
    for pasta in commands agents plugins; do
        igual "$(cat "$BASE/.claude/$pasta/item.md")" "conteudo de $pasta"
    done
}

# So roda onde o zsh existe: confere que o mesmo arquivo carrega e funciona no zsh.
t_zsh() {
    command -v zsh >/dev/null 2>&1 || pular 'zsh nao instalado'
    nova_conta 2 segunda@exemplo.com
    respostas 2
    zsh -c ". '$SELETOR'; claude --zsh" 2>/dev/null || falha 'o seletor falhou no zsh'
    igual "$(chamadas)" "CONFIG=[$(caminho "$BASE/.claude-conta2")] ARGS=[--zsh]"
}

printf 'Seletor de contas (bash)\n'
teste 'lista as contas pelo e-mail e marca a principal' t_lista
teste 'mostra "(sem login)" e nao oferece remover com uma conta so' t_sem_login
teste 'mostra o login atual e a organizacao, e nao o historico de contas' t_login_atual
teste 'mostra "(sem login)" quando a pasta so tem historico de contas' t_so_historico
teste 'mostra a organizacao da conta extra no menu e na remocao' t_organizacao_conta_extra
teste 'Enter abre a conta principal, sem CLAUDE_CONFIG_DIR' t_enter_principal
teste 'escolher uma conta extra abre o Claude na pasta dela' t_conta_extra
teste 'a conta extra compartilha commands, agents e plugins por link' t_compartilha
teste 'atualiza o settings.json da conta extra a cada abertura' t_settings_atualizado
teste 'abre a conta extra mesmo sem settings.json na principal' t_sem_settings
teste 'N cria a proxima pasta numerada e abre nela' t_adicionar
teste 'a primeira conta extra e a conta2' t_primeira_extra
teste 'ordena as contas pelo numero, nao pelo nome da pasta' t_ordem_numerica
teste 'remove a conta extra com REMOVER e nao toca na principal' t_remover
teste 'nao remove quando a confirmacao nao e exatamente REMOVER' t_remover_cancelado
teste 'nao remove a conta principal' t_remover_principal
teste 'a remocao recusa pastas que nao sao de conta' t_remover_recusa_pasta_estranha
teste 'avisa opcao invalida e mostra o menu de novo' t_opcao_invalida
teste 'sem resposta no terminal, nao abre nada' t_sem_resposta
teste 'repassa os argumentos ao Claude' t_argumentos
teste 'a entrada por pipe chega ao Claude' t_entrada_por_pipe
teste 'conta criada pelo PowerShell (junctions) e vista e removida' t_conta_do_powershell
teste 'o mesmo arquivo funciona no zsh' t_zsh

# Limpeza segura: desfaz qualquer link que tenha sobrado antes de apagar a pasta temporaria.
find "$TMP" -type l -print 2>/dev/null | while IFS= read -r link; do rm -f "$link"; done
rm -rf "$TMP"

printf 'Passaram: %s  Falharam: %s  Pulados: %s\n' "$PASSOU" "$FALHOU" "$PULADOS"
[ "$FALHOU" -eq 0 ]
