# Claude Code: seletor de contas (estilo login do Google), para bash e zsh.
# Ao digitar "claude", lista as contas cadastradas e oferece adicionar ou remover.
#   - Conta principal: pasta padrao (~/.claude). Nao pode ser removida pelo menu.
#   - Demais contas: pastas ~/.claude-conta2, ~/.claude-conta3, ...
# Toda conta extra usa a mesma configuracao da principal:
#   - commands, agents e plugins sao links para ~/.claude
#     (link simbolico no macOS/Linux; junction no Git Bash do Windows)
#   - CLAUDE.md so importa o ~/.claude/CLAUDE.md
#   - settings.json e copiado de ~/.claude a cada abertura
# Edite a configuracao sempre em ~/.claude.
#
# Este arquivo e instalado pelo manual-claude (install.sh --seletor-contas) e carregado
# pelo ~/.bashrc e pelo ~/.zshrc. Nao edite a copia instalada: edite no repositorio e
# rode o instalador de novo.
#
# Escrito sem recursos exclusivos do bash (sem arrays, sem "read -p"), para rodar
# igual no zsh.

# Um alias "claude" antigo impediria a definicao da funcao.
unalias claude 2>/dev/null || true

# Pasta onde ficam .claude, .claude.json e as pastas .claude-contaN.
# A variavel CLAUDE_CONTAS_HOME existe para os testes; no uso normal vale o $HOME.
_claude_contas_base() {
    printf '%s' "${CLAUDE_CONTAS_HOME:-$HOME}"
}

_claude_contas_windows() {
    case "$(uname -s 2>/dev/null)" in
        MINGW*|MSYS*|CYGWIN*) return 0 ;;
        *) return 1 ;;
    esac
}

# Rotulo da conta no menu: "email - Organizacao" do login atual, ou so o e-mail.
# $1 = pasta da conta (vazio = conta principal)
# Le so o objeto "oauthAccount" (o login atual) do .claude.json. O arquivo tambem tem
# "knownAccounts", um historico das contas que ja logaram na pasta, com os mesmos
# campos; por isso nao basta pegar o primeiro "emailAddress" do arquivo.
_claude_contas_rotulo() {
    local arquivo rotulo
    if [ -n "$1" ]; then arquivo="$1/.claude.json"; else arquivo="$(_claude_contas_base)/.claude.json"; fi
    rotulo=''
    if [ -f "$arquivo" ]; then
        rotulo=$(awk '
            # Valor de um campo de texto dentro do objeto de login ("" se nao existir).
            function campo(nome,    resto, total, i, c, v) {
                if (!match(login, "\"" nome "\"[ \t\r\n]*:[ \t\r\n]*\"")) return ""
                resto = substr(login, RSTART + RLENGTH)
                total = length(resto)
                v = ""
                for (i = 1; i <= total; i++) {
                    c = substr(resto, i, 1)
                    if (c == "\\") { i++; v = v substr(resto, i, 1); continue }
                    if (c == "\"") break
                    v = v c
                }
                return v
            }
            {
                linha = $0
                if (!achou) {
                    if (!match(linha, /"oauthAccount"[ \t]*:/)) next
                    achou = 1
                    linha = substr(linha, RSTART + RLENGTH)
                }
                total = length(linha)
                for (i = 1; i <= total; i++) {
                    c = substr(linha, i, 1)
                    if (nivel == 0) {
                        # Antes da chave de abertura so pode haver espaco; outro valor
                        # (por exemplo null) quer dizer que nao ha login.
                        if (c == "{") { nivel = 1; login = "{" }
                        else if (c != " " && c != "\t" && c != "\r") exit
                        continue
                    }
                    login = login c
                    if (texto) {
                        if (c == "\\") { i++; login = login substr(linha, i, 1) }
                        else if (c == "\"") texto = 0
                    }
                    else if (c == "\"") texto = 1
                    else if (c == "{") nivel++
                    else if (c == "}") { nivel--; if (nivel == 0) { completo = 1; exit } }
                }
                if (nivel > 0) login = login "\n"
            }
            END {
                if (!completo) exit
                email = campo("emailAddress")
                if (email == "") exit
                org = campo("organizationName")
                if (org == "") print email; else print email " - " org
            }
        ' "$arquivo")
    fi
    printf '%s' "${rotulo:-(sem login)}"
}

# Lista as contas extras, uma por linha, como "numero<TAB>pasta", em ordem numerica.
_claude_contas_lista() {
    local d n
    find "$(_claude_contas_base)" -maxdepth 1 -type d -name '.claude-conta*' 2>/dev/null |
    while IFS= read -r d; do
        n=$(printf '%s' "${d##*/}" | tr -cd '0-9')
        printf '%s\t%s\n' "$((10#${n:-0}))" "$d"
    done | sort -n
}

# $1 = pasta real em ~/.claude, $2 = link a criar na pasta da conta
_claude_contas_link() {
    if _claude_contas_windows; then
        # No Git Bash "ln -s" faz copia em vez de link; a junction e o que o PowerShell usa.
        cmd //c mklink //J "$(cygpath -w "$2")" "$(cygpath -w "$1")" >/dev/null 2>&1
    else
        ln -s "$1" "$2"
    fi
}

_claude_contas_sync() {
    local dir origem pasta
    dir="$1"
    origem="$(_claude_contas_base)/.claude"
    mkdir -p "$dir"
    for pasta in commands agents plugins; do
        if [ -e "$origem/$pasta" ] && [ ! -e "$dir/$pasta" ] && [ ! -L "$dir/$pasta" ]; then
            _claude_contas_link "$origem/$pasta" "$dir/$pasta"
        fi
    done
    if [ ! -e "$dir/CLAUDE.md" ]; then printf '@~/.claude/CLAUDE.md\n' > "$dir/CLAUDE.md"; fi
    if [ -f "$origem/settings.json" ]; then cp -f "$origem/settings.json" "$dir/settings.json"; fi
    return 0
}

# Apaga uma pasta de conta sem seguir links: primeiro desfaz todos os links e so depois
# apaga a pasta. O conteudo real de ~/.claude nunca e tocado.
_claude_contas_remover() {
    local pasta link
    pasta="$1"
    case "${pasta##*/}" in
        .claude-conta[0-9]*) ;;
        *) printf 'Pasta inesperada, nada foi removido: %s\n' "$pasta" >&2; return 1 ;;
    esac
    [ -d "$pasta" ] || return 1
    find "$pasta" -type l -print | while IFS= read -r link; do
        rm -f "$link"
    done
    if [ -n "$(find "$pasta" -type l -print | head -n 1)" ]; then
        printf 'Nao foi possivel desfazer os links da conta.\n' >&2
        return 1
    fi
    rm -rf "$pasta"
    [ ! -e "$pasta" ]
}

claude() {
    local base tty lista total r q c dir num d i maior alvo rotulo
    base="$(_claude_contas_base)"
    # O menu le do terminal, e nao da entrada padrao, para nao consumir o que vem por
    # pipe e deve chegar ao Claude. CLAUDE_CONTAS_TTY existe para os testes.
    tty="${CLAUDE_CONTAS_TTY:-/dev/tty}"
    dir=''

    {
        while :; do
            lista="$(_claude_contas_lista)"
            total=1
            if [ -n "$lista" ]; then total=$(( $(printf '%s\n' "$lista" | wc -l) + 1 )); fi

            printf 'Escolha uma conta do Claude:\n' >&2
            printf ' [1] %s (principal)\n' "$(_claude_contas_rotulo '')" >&2
            i=1
            while IFS='	' read -r num d; do
                [ -n "$d" ] || continue
                i=$((i + 1))
                printf ' [%s] %s\n' "$i" "$(_claude_contas_rotulo "$d")" >&2
            done <<EOF
$lista
EOF
            printf ' [N] Adicionar outra conta\n' >&2
            if [ "$total" -gt 1 ]; then printf ' [R] Remover uma conta\n' >&2; fi

            printf 'Conta (Enter = 1): ' >&2
            IFS= read -r r <&3 || { printf '\nSem resposta. Nada foi aberto.\n' >&2; return 1; }
            [ -n "$r" ] || r=1

            case "$r" in
                n|N)
                    maior=$(printf '%s\n' "$lista" | tail -n 1 | cut -f1)
                    dir="$base/.claude-conta$(( ${maior:-1} + 1 ))"
                    printf 'Conta nova criada. O Claude vai pedir o login.\n' >&2
                    break
                    ;;
                r|R)
                    if [ "$total" -le 1 ]; then
                        printf 'Opcao invalida.\n\n' >&2
                        continue
                    fi
                    printf 'Numero da conta a remover (Enter = cancelar): ' >&2
                    IFS= read -r q <&3 || { printf '\nSem resposta. Nada foi aberto.\n' >&2; return 1; }
                    case "$q" in
                        '') ;;
                        *[!0-9]*) printf 'Opcao invalida.\n' >&2 ;;
                        *)
                            q=$((10#$q))
                            if [ "$q" -ge 2 ] && [ "$q" -le "$total" ]; then
                                alvo=$(printf '%s\n' "$lista" | sed -n "$((q - 1))p" | cut -f2-)
                                rotulo="$(_claude_contas_rotulo "$alvo")"
                                printf 'Isso apaga o login e o historico de conversas de: %s\n' "$rotulo" >&2
                                printf 'Pasta: %s\n' "$alvo" >&2
                                printf 'Digite REMOVER para confirmar: ' >&2
                                IFS= read -r c <&3 || { printf '\nSem resposta. Nada foi aberto.\n' >&2; return 1; }
                                if [ "$c" = 'REMOVER' ]; then
                                    if _claude_contas_remover "$alvo"; then
                                        printf 'Conta removida.\n' >&2
                                    else
                                        printf 'Nao foi possivel remover tudo.\n' >&2
                                        printf 'Feche as sessoes do Claude abertas nessa conta e tente de novo.\n' >&2
                                    fi
                                else
                                    printf 'Remocao cancelada.\n' >&2
                                fi
                            elif [ "$q" -eq 1 ]; then
                                printf 'A conta principal nao pode ser removida.\n' >&2
                            else
                                printf 'Opcao invalida.\n' >&2
                            fi
                            ;;
                    esac
                    printf '\n' >&2
                    ;;
                *[!0-9]*)
                    printf 'Opcao invalida.\n\n' >&2
                    ;;
                *)
                    r=$((10#$r))
                    if [ "$r" -ge 1 ] && [ "$r" -le "$total" ]; then
                        if [ "$r" -gt 1 ]; then
                            dir=$(printf '%s\n' "$lista" | sed -n "$((r - 1))p" | cut -f2-)
                        fi
                        break
                    fi
                    printf 'Opcao invalida.\n\n' >&2
                    ;;
            esac
        done
    } 3< "$tty" || return 1

    if [ -n "$dir" ]; then
        _claude_contas_sync "$dir"
        if _claude_contas_windows; then dir="$(cygpath -w "$dir")"; fi
        export CLAUDE_CONFIG_DIR="$dir"
    else
        unset CLAUDE_CONFIG_DIR
    fi

    command claude "$@"
}
