#!/usr/bin/env bash
# Instala o manual-claude no Claude Code (macOS / Linux / Git Bash)
# Uso: ./install.sh [--sem-settings]
# Mesmo comportamento do install.ps1. Ajustar o settings.json exige jq;
# sem jq, o script mostra o que adicionar manualmente.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)/global"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
BACKUP_DIR="$CLAUDE_DIR/manual-claude-backups/$(date +%Y%m%d-%H%M%S)"
IMPORT_LINE='@~/.claude/manual-claude/MANUAL.md'
SEM_SETTINGS=0
[ "${1:-}" = "--sem-settings" ] && SEM_SETTINGS=1

backup() {
  [ -f "$1" ] || return 0
  local rel="${1#$CLAUDE_DIR/}"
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

echo "[1/4] Manual e templates"
copy_with_backup "$SRC/MANUAL.md" "$CLAUDE_DIR/manual-claude/MANUAL.md"
(cd "$SRC" && find templates -type f) | while read -r f; do
  copy_with_backup "$SRC/$f" "$CLAUDE_DIR/manual-claude/$f"
done

echo "[2/4] Comandos e agente"
for dir in commands agents; do
  for f in "$SRC/$dir"/*.md; do
    copy_with_backup "$f" "$CLAUDE_DIR/$dir/$(basename "$f")"
  done
done

echo "[3/4] CLAUDE.md global"
CLAUDE_MD="$CLAUDE_DIR/CLAUDE.md"
if [ -f "$CLAUDE_MD" ] && grep -qF "$IMPORT_LINE" "$CLAUDE_MD"; then
  echo "  import ja existe, nada a fazer"
else
  backup "$CLAUDE_MD"
  printf '\n# Manual de trabalho\n%s\n' "$IMPORT_LINE" >> "$CLAUDE_MD"
  echo "  import adicionado"
fi

echo "[4/4] settings.json"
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

echo
echo "Pronto. Abra uma nova sessao do Claude Code e rode /iniciar (ou /init)."
[ -d "$BACKUP_DIR" ] && echo "Backups em: $BACKUP_DIR"
exit 0
