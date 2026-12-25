#!/bin/sh
# Keeps only the most recent copies made before each deploy, so old copies with customer data
# don't pile up on the server's disk: the database backups (kzchat-*.dump and zapo-*.dump) and
# the containers' logs (logs/<serviço>-*.log.gz).
#
# Uso: ./prune-backups.sh   (variáveis opcionais: BACKUP_DIR, KEEP)
set -eu

BACKUP_DIR="${BACKUP_DIR:-/root/backups}"
KEEP="${KEEP:-10}"

# prune <padrão> <nome>: newest first; everything past the first KEEP is removed
prune() {
  ls -1t $1 2>/dev/null | tail -n +"$((KEEP + 1))" | while read -r old; do
    rm -f -- "$old"
    echo "Removido: $old"
  done
  echo "$2: $(ls -1 $1 2>/dev/null | wc -l) mantidos"
}

for prefix in kzchat zapo; do
  prune "$BACKUP_DIR/$prefix-*.dump" "$prefix (backups)"
done

for service in rails sidekiq zapo-gateway kzsign; do
  prune "$BACKUP_DIR/logs/$service-*.log.gz" "$service (logs)"
done
