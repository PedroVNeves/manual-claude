#!/usr/bin/env bash
# Testes do install.sh com o seletor de contas.
# Uso: bash tests/instalador.test.sh
# Sem dependencias: usa so o bash. O instalador sempre roda com HOME e CLAUDE_DIR
# apontando para uma pasta temporaria e com --sem-settings. O ~/.claude real e os
# arquivos reais do shell nunca sao tocados.
set -u

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
INSTALADOR="$RAIZ/install.sh"
MARCA='# manual-claude: seletor de contas'
HOME_REAL="$HOME"
TMP="$(mktemp -d)"
PASSOU=0
FALHOU=0
PULADOS=0

falha() { printf '      %s\n' "$*"; exit 1; }
pular() { printf '%s' "$*"; exit 77; }
igual() { [ "$1" = "$2" ] || falha "esperado: [$2]  recebido: [$1]"; }
contem() { case "$1" in *"$2"*) ;; *) falha "nao contem [$2]: $1" ;; esac; }
existe() { [ -e "$1" ] || falha "nao existe: $1"; }
nao_existe() { [ ! -e "$1" ] || falha "nao devia existir: $1"; }
marcas() { grep -cxF "$MARCA" "$1" 2>/dev/null || true; }
soma() { cksum < "$1"; }

novo_ambiente() {
    CASA="$(mktemp -d "$TMP/casa.XXXXXX")"
    [ "$CASA" != "$HOME_REAL" ] || falha 'a pasta de teste nao pode ser o HOME real'
}

# Roda o instalador com a casa falsa. $1 = caminho extra para o PATH (ou vazio).
instalar() {
    local extra="$1"; shift
    HOME="$CASA" CLAUDE_DIR="$CASA/.claude" ZDOTDIR='' PATH="${extra:+$extra:}$PATH" \
        bash "$INSTALADOR" --sem-settings "$@" 2>&1
}

teste() {
    local nome="$1" funcao="$2" saida rc
    saida="$( ( novo_ambiente; "$funcao" ) 2>&1 )"
    rc=$?
    if [ "$rc" -eq 0 ]; then
        PASSOU=$((PASSOU + 1)); printf ' [+] %s\n' "$nome"
    elif [ "$rc" -eq 77 ]; then
        PULADOS=$((PULADOS + 1)); printf ' [ ] %s (pulado: %s)\n' "$nome" "$saida"
    else
        FALHOU=$((FALHOU + 1)); printf ' [-] %s\n%s\n' "$nome" "$saida"
    fi
}

t_sem_opcao_nao_altera() {
    printf 'alias ll="ls -l"\n' > "$CASA/.bashrc"
    printf 'alias ll="ls -l"\n' > "$CASA/.zshrc"
    local antes_b antes_z saida
    antes_b="$(soma "$CASA/.bashrc")"; antes_z="$(soma "$CASA/.zshrc")"
    saida="$(instalar '')" || falha "instalador falhou: $saida"
    contem "$saida" 'pulado (use --seletor-contas'
    igual "$(soma "$CASA/.bashrc")" "$antes_b"
    igual "$(soma "$CASA/.zshrc")" "$antes_z"
}

t_sem_opcao_nao_cria() {
    instalar '' >/dev/null || falha 'instalador falhou'
    nao_existe "$CASA/.bashrc"
    nao_existe "$CASA/.zshrc"
}

t_copia_o_script() {
    instalar '' >/dev/null || falha 'instalador falhou'
    existe "$CASA/.claude/manual-claude/contas/claude-contas.sh"
    existe "$CASA/.claude/manual-claude/MANUAL.md"
    existe "$CASA/.claude/manual-claude/templates/spec.md"
}

t_cria_bashrc() {
    local saida; saida="$(instalar '' --seletor-contas)" || falha "instalador falhou: $saida"
    contem "$saida" '.bashrc criado'
    igual "$(marcas "$CASA/.bashrc")" 1
    contem "$(cat "$CASA/.bashrc")" 'claude-contas.sh'
}

t_mantem_conteudo_e_faz_backup() {
    # Sem quebra de linha no fim, de proposito: o bloco nao pode colar na ultima linha.
    printf '# meu bashrc\nalias ll="ls -l"' > "$CASA/.bashrc"
    cp "$CASA/.bashrc" "$CASA/original"
    local saida; saida="$(instalar '' --seletor-contas)" || falha "instalador falhou: $saida"
    contem "$saida" '.bashrc atualizado'
    igual "$(head -n 2 "$CASA/.bashrc")" "$(cat "$CASA/original")"
    igual "$(marcas "$CASA/.bashrc")" 1
    local backup; backup="$(find "$CASA/.claude/manual-claude-backups" -path '*/perfil/.bashrc' | head -n 1)"
    [ -n "$backup" ] || falha 'nao achei o backup do .bashrc'
    cmp -s "$backup" "$CASA/original" || falha 'o backup e diferente do original'
}

t_duas_vezes_nao_duplica() {
    printf 'alias ll="ls -l"\n' > "$CASA/.bashrc"
    instalar '' --seletor-contas >/dev/null || falha 'instalador falhou'
    local primeira saida; primeira="$(soma "$CASA/.bashrc")"
    saida="$(instalar '' --seletor-contas)" || falha "instalador falhou: $saida"
    contem "$saida" 'ja esta instalado'
    igual "$(soma "$CASA/.bashrc")" "$primeira"
    igual "$(marcas "$CASA/.bashrc")" 1
}

t_avisa_funcao_propria() {
    local definicao antes saida
    for definicao in 'claude() {' 'function claude {' 'function claude() {' 'alias claude="claude --foo"'; do
        printf '%s\n' "$definicao" > "$CASA/.bashrc"
        antes="$(soma "$CASA/.bashrc")"
        saida="$(instalar '' --seletor-contas)" || falha "instalador falhou: $saida"
        contem "$saida" "AVISO: .bashrc ja define um 'claude' proprio"
        igual "$(soma "$CASA/.bashrc")" "$antes"
    done
}

t_nome_parecido_nao_confunde() {
    printf 'claude-dev() { echo outra coisa; }\nfunction claudex { :; }\n' > "$CASA/.bashrc"
    local saida; saida="$(instalar '' --seletor-contas)" || falha "instalador falhou: $saida"
    contem "$saida" '.bashrc atualizado'
    igual "$(marcas "$CASA/.bashrc")" 1
}

t_zshrc_existente() {
    printf 'alias ll="ls -l"\n' > "$CASA/.zshrc"
    instalar '' --seletor-contas >/dev/null || falha 'instalador falhou'
    igual "$(marcas "$CASA/.zshrc")" 1
    contem "$(head -n 1 "$CASA/.zshrc")" 'alias ll'
    instalar '' --seletor-contas >/dev/null || falha 'instalador falhou'
    igual "$(marcas "$CASA/.zshrc")" 1
}

t_zshrc_criado_com_zsh() {
    mkdir -p "$CASA/bin"
    printf '#!/bin/sh\nexit 0\n' > "$CASA/bin/zsh"
    chmod +x "$CASA/bin/zsh"
    instalar "$CASA/bin" --seletor-contas >/dev/null || falha 'instalador falhou'
    igual "$(marcas "$CASA/.zshrc")" 1
}

t_zshrc_nao_criado_sem_zsh() {
    command -v zsh >/dev/null 2>&1 && pular 'zsh esta instalado nesta maquina'
    local saida; saida="$(instalar '' --seletor-contas)" || falha "instalador falhou: $saida"
    contem "$saida" 'zsh nao encontrado'
    nao_existe "$CASA/.zshrc"
}

t_bashrc_define_o_seletor() {
    printf 'alias ll="ls -l"\n' > "$CASA/.bashrc"
    instalar '' --seletor-contas >/dev/null || falha 'instalador falhou'
    local tipo
    tipo="$(HOME="$CASA" bash -c '. "$HOME/.bashrc"; type -t claude; type -t _claude_contas_sync')"
    igual "$tipo" "$(printf 'function\nfunction')"
}

t_troca_bloco_antigo() {
    printf 'alias ll="ls -l"\n%s\n. /caminho/antigo/claude-contas.sh\nalias la="ls -a"\n' "$MARCA" > "$CASA/.bashrc"
    instalar '' --seletor-contas >/dev/null || falha 'instalador falhou'
    igual "$(marcas "$CASA/.bashrc")" 1
    if grep -q '/caminho/antigo' "$CASA/.bashrc"; then falha 'a linha antiga continua no arquivo'; fi
    igual "$(head -n 1 "$CASA/.bashrc")" 'alias ll="ls -l"'
    igual "$(tail -n 1 "$CASA/.bashrc")" 'alias la="ls -a"'
}

t_opcao_desconhecida() {
    local saida
    if saida="$(instalar '' --nao-existe)"; then falha 'devia falhar com opcao desconhecida'; fi
    contem "$saida" 'Opcao desconhecida: --nao-existe'
    nao_existe "$CASA/.claude/manual-claude"
}

printf 'install.sh e o seletor de contas\n'
teste 'sem --seletor-contas nao altera .bashrc nem .zshrc' t_sem_opcao_nao_altera
teste 'sem --seletor-contas nao cria .bashrc nem .zshrc' t_sem_opcao_nao_cria
teste 'copia o manual, os templates e o script do seletor' t_copia_o_script
teste 'com --seletor-contas cria o .bashrc quando ele nao existe' t_cria_bashrc
teste 'mantem o conteudo anterior e faz backup' t_mantem_conteudo_e_faz_backup
teste 'rodar duas vezes nao duplica o bloco' t_duas_vezes_nao_duplica
teste 'avisa e nao altera quando ja existe um claude proprio' t_avisa_funcao_propria
teste 'nao confunde nomes parecidos com claude' t_nome_parecido_nao_confunde
teste 'altera um .zshrc que ja existe, sem duplicar' t_zshrc_existente
teste 'cria o .zshrc quando o zsh esta instalado' t_zshrc_criado_com_zsh
teste 'nao cria o .zshrc quando o zsh nao existe' t_zshrc_nao_criado_sem_zsh
teste 'o .bashrc alterado passa a definir o seletor' t_bashrc_define_o_seletor
teste 'troca um bloco antigo que aponta para outro lugar' t_troca_bloco_antigo
teste 'recusa opcao desconhecida sem instalar nada' t_opcao_desconhecida

rm -rf "$TMP"

printf 'Passaram: %s  Falharam: %s  Pulados: %s\n' "$PASSOU" "$FALHOU" "$PULADOS"
[ "$FALHOU" -eq 0 ]
