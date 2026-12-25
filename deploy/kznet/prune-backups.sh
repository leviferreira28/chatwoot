#!/bin/sh
# Keeps only the most recent database backups made before each deploy (kzchat-*.dump and
# zapo-*.dump), so old copies with customer data don't pile up on the server's disk.
#
# Uso: ./prune-backups.sh   (variáveis opcionais: BACKUP_DIR, KEEP)
set -eu

BACKUP_DIR="${BACKUP_DIR:-/root/backups}"
KEEP="${KEEP:-10}"

for prefix in kzchat zapo; do
  # Newest first; everything past the first KEEP is removed
  ls -1t "$BACKUP_DIR"/"$prefix"-*.dump 2>/dev/null | tail -n +"$((KEEP + 1))" | while read -r old; do
    rm -f -- "$old"
    echo "Removido: $old"
  done
  echo "$prefix: $(ls -1 "$BACKUP_DIR"/"$prefix"-*.dump 2>/dev/null | wc -l) backups mantidos em $BACKUP_DIR"
done
