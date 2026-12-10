#!/usr/bin/env bash
# Instala o manual-claude no Claude Code (macOS / Linux / Git Bash)
# Uso: ./install.sh [--sem-settings] [--seletor-contas]
# Mesmo comportamento do install.ps1. Ajustar o settings.json exige jq;
# sem jq, o script mostra o que adicionar manualmente.
#
# --seletor-contas: faz o ~/.bashrc (e o ~/.zshrc, se existir ou se o zsh estiver
# instalado) carregar o seletor de contas: o comando "claude" passa a perguntar qual
# conta usar. Sem essa opcao, os arquivos do shell nao sao tocados.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)/global"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
BACKUP_DIR="$CLAUDE_DIR/manual-claude-backups/$(date +%Y%m%d-%H%M%S)"
IMPORT_LINE='@~/.claude/manual-claude/MANUAL.md'
SEM_SETTINGS=0
SELETOR_CONTAS=0
for arg in "$@"; do
  case "$arg" in
    --sem-settings) SEM_SETTINGS=1 ;;
    --seletor-contas) SELETOR_CONTAS=1 ;;
    *) echo "Opcao desconhecida: $arg" >&2
       echo "Uso: ./install.sh [--sem-settings] [--seletor-contas]" >&2
       exit 2 ;;
  esac
done

# $2 so e informado para arquivos de fora de $CLAUDE_DIR (os arquivos do shell).
backup() {
  [ -f "$1" ] || return 0
  local rel="${2:-${1#$CLAUDE_DIR/}}"
  mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
  cp "$1" "$BACKUP_DIR/$rel"
  echo "  backup: $rel"
}

copy_with_backup() {
  if [ -f "$2" ] && ! cmp -s "$1" "$2"; then backup "$2"; fi
  mkdir -p "$(dirname "$2")"
  cp "$1" "$2"
}

echo "Instalando manual-claude em $CLAUDE_DIR"
mkdir -p "$CLAUDE_DIR"

echo "[1/5] Manual, templates e seletor de contas"
copy_with_backup "$SRC/MANUAL.md" "$CLAUDE_DIR/manual-claude/MANUAL.md"
(cd "$SRC" && find templates contas -type f) | while read -r f; do
  copy_with_backup "$SRC/$f" "$CLAUDE_DIR/manual-claude/$f"
done

echo "[2/5] Comandos e agente"
for dir in commands agents; do
  for f in "$SRC/$dir"/*.md; do
    copy_with_backup "$f" "$CLAUDE_DIR/$dir/$(basename "$f")"
  done
done

echo "[3/5] CLAUDE.md global"
CLAUDE_MD="$CLAUDE_DIR/CLAUDE.md"
if [ -f "$CLAUDE_MD" ] && grep -qF "$IMPORT_LINE" "$CLAUDE_MD"; then
  echo "  import ja existe, nada a fazer"
else
  backup "$CLAUDE_MD"
  printf '\n# Manual de trabalho\n%s\n' "$IMPORT_LINE" >> "$CLAUDE_MD"
  echo "  import adicionado"
fi

echo "[4/5] settings.json"
SETTINGS="$CLAUDE_DIR/settings.json"
if [ "$SEM_SETTINGS" = 1 ]; then
  echo "  pulado (--sem-settings)"
elif command -v jq >/dev/null 2>&1; then
  [ -s "$SETTINGS" ] || echo '{}' > "$SETTINGS"
  NEW=$(jq '.attribution.commit = "" | .attribution.pr = ""
    | .permissions.ask = (((.permissions.ask // []) + ["Bash(git commit:*)","Bash(git push:*)"]) | unique)' "$SETTINGS")
  if [ "$NEW" != "$(jq . "$SETTINGS")" ]; then
    backup "$SETTINGS"
    printf '%s\n' "$NEW" > "$SETTINGS"
    echo "  atribuicao desligada e commit/push sempre pedem permissao"
  else
    echo "  ja estava configurado"
  fi
else
  echo "  jq nao encontrado. Adicione manualmente ao $SETTINGS:"
  echo '  "attribution": { "commit": "", "pr": "" },'
  echo '  "permissions": { "ask": ["Bash(git commit:*)", "Bash(git push:*)"] }'
fi

# 5. Seletor de contas nos arquivos do shell (so quando pedido)
MARCA='# manual-claude: seletor de contas'
if [ "$CLAUDE_DIR" = "$HOME/.claude" ]; then
  # Pasta padrao: usa $HOME, para valer tambem se o arquivo for para outra maquina.
  REF='"$HOME/.claude/manual-claude/contas/claude-contas.sh"'
else
  REF="'$(printf '%s' "$CLAUDE_DIR/manual-claude/contas/claude-contas.sh" | sed "s/'/'\\\\''/g")'"
fi
LINHA="if [ -f $REF ]; then . $REF; fi"
SELETOR_INSTALADO=0

# Devolve o arquivo sem o bloco do seletor (a marca e a linha seguinte).
sem_bloco() {
  awk -v marca="$MARCA" '$0 == marca { pular = 1; next } pular { pular = 0; next } { print }' "$1"
}

instalar_seletor_em() {
  local rc="$1" nome tmp
  nome="$(basename "$rc")"
  if [ ! -f "$rc" ]; then
    mkdir -p "$(dirname "$rc")"
    printf '%s\n%s\n' "$MARCA" "$LINHA" > "$rc"
    echo "  $nome criado"
    SELETOR_INSTALADO=1
    return 0
  fi
  if sem_bloco "$rc" | grep -Eq '^[[:space:]]*(function[[:space:]]+claude([[:space:]]*\(\))?[[:space:]]*(\{.*)?$|claude[[:space:]]*\(\)|alias[[:space:]]+claude=)'; then
    echo "  AVISO: $nome ja define um 'claude' proprio (funcao ou alias). Nada foi alterado."
    echo "  Arquivo: $rc"
    echo "  Remova essa definicao e rode o instalador de novo com --seletor-contas."
    return 0
  fi
  if grep -qxF "$MARCA" "$rc" && grep -qxF "$LINHA" "$rc"; then
    echo "  $nome: ja esta instalado, nada a fazer"
    SELETOR_INSTALADO=1
    return 0
  fi
  backup "$rc" "perfil/$nome"
  if grep -qxF "$MARCA" "$rc"; then
    # Bloco antigo apontando para outro lugar: troca so a linha do bloco.
    tmp="$(mktemp)"
    awk -v marca="$MARCA" -v linha="$LINHA" \
      '$0 == marca { print; print linha; pular = 1; next } pular { pular = 0; next } { print }' "$rc" > "$tmp"
    cat "$tmp" > "$rc"
    rm -f "$tmp"
  else
    if [ -s "$rc" ]; then
      # Garante que o conteudo anterior termina em quebra de linha e separa com uma linha vazia.
      if [ -n "$(tail -c 1 "$rc")" ]; then printf '\n' >> "$rc"; fi
      printf '\n' >> "$rc"
    fi
    printf '%s\n%s\n' "$MARCA" "$LINHA" >> "$rc"
  fi
  echo "  $nome atualizado (conteudo anterior mantido)"
  SELETOR_INSTALADO=1
}

echo "[5/5] Seletor de contas"
if [ "$SELETOR_CONTAS" != 1 ]; then
  echo "  pulado (use --seletor-contas para instalar)"
else
  instalar_seletor_em "$HOME/.bashrc"
  ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"
  if [ -f "$ZSHRC" ] || command -v zsh >/dev/null 2>&1; then
    instalar_seletor_em "$ZSHRC"
  else
    echo "  .zshrc: zsh nao encontrado, nada a fazer"
  fi
fi

echo
echo "Pronto. Abra uma nova sessao do Claude Code e rode /iniciar (ou /init)."
[ "$SELETOR_INSTALADO" = 1 ] && echo "Seletor de contas: abra um terminal novo e digite claude."
[ -d "$BACKUP_DIR" ] && echo "Backups em: $BACKUP_DIR"
exit 0
