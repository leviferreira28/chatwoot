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

read_env() {
  sed -n "s/^$1=//p" "$ENV_FILE"
}

# The stack's Evolution Go (unofficial WhatsApp) gets its server key once, here, so an
# older env file needs no manual edit. Rails reads the same variables.
if ! grep -q '^EVOLUTION_GO_API_KEY=' "$ENV_FILE"; then
  printf '\nEVOLUTION_GO_URL=http://evolution-go:8080\nEVOLUTION_GO_API_KEY=%s\n' "$(openssl rand -hex 32)" >> "$ENV_FILE"
  echo "Chave do Evolution Go criada em $ENV_FILE."
fi

CHATWOOT_DOMAIN="$(read_env CHATWOOT_DOMAIN)"
# Postgres and redis get only their passwords, so other edits to ENV_FILE don't restart them
POSTGRES_PASSWORD="$(read_env POSTGRES_PASSWORD)"
REDIS_PASSWORD="$(read_env REDIS_PASSWORD)"
# Evolution Go (unofficial WhatsApp) shares the server key with rails/sidekiq
EVOLUTION_GO_API_KEY="$(read_env EVOLUTION_GO_API_KEY)"
export IMAGE ENV_FILE CHATWOOT_DOMAIN POSTGRES_PASSWORD REDIS_PASSWORD EVOLUTION_GO_API_KEY

if ! docker service inspect "${STACK}_postgres" >/dev/null 2>&1; then
  echo "Primeira implantação: subindo só postgres e redis."
  APP_REPLICAS=0 docker stack deploy --detach=false -c "$DIR/stack.yml" "$STACK"
fi

"$DIR/migrate.sh" "$IMAGE"

APP_REPLICAS=1 docker stack deploy --detach=false -c "$DIR/stack.yml" "$STACK"
echo "Stack $STACK em $IMAGE: https://$CHATWOOT_DOMAIN"
