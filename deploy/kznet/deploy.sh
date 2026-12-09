#!/bin/sh
# Implanta ou atualiza a stack: sobe postgres/redis, roda as migrations com a
# imagem nova e só então coloca rails e sidekiq nessa imagem.
#
# Uso: ./deploy.sh <imagem>   (variáveis opcionais: ENV_FILE, STACK)
set -eu

IMAGE="${1:?informe a imagem, ex.: kznet/chatwoot:e220c42dc}"
ENV_FILE="${ENV_FILE:-/etc/kzchat/kzchat.env}"
STACK="${STACK:-kzchat}"
DIR="$(cd "$(dirname "$0")" && pwd)"

CHATWOOT_DOMAIN="$(sed -n 's/^CHATWOOT_DOMAIN=//p' "$ENV_FILE")"
export IMAGE ENV_FILE CHATWOOT_DOMAIN

if ! docker service inspect "${STACK}_postgres" >/dev/null 2>&1; then
  echo "Primeira implantação: subindo só postgres e redis."
  APP_REPLICAS=0 docker stack deploy --detach=false -c "$DIR/stack.yml" "$STACK"
fi

"$DIR/migrate.sh" "$IMAGE"

APP_REPLICAS=1 docker stack deploy --detach=false -c "$DIR/stack.yml" "$STACK"
echo "Stack $STACK em $IMAGE: https://$CHATWOOT_DOMAIN"
