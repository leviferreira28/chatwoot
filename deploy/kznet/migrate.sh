#!/bin/sh
# Roda as migrations (rails db:chatwoot_prepare: cria o banco na primeira vez,
# migra nas seguintes) num container avulso ligado à rede interna da stack.
#
# Uso: ./migrate.sh <imagem>   (variáveis opcionais: ENV_FILE, STACK)
set -eu

IMAGE="${1:?informe a imagem, ex.: kznet/chatwoot:e220c42dc}"
ENV_FILE="${ENV_FILE:-/etc/kzchat/kzchat.env}"
STACK="${STACK:-kzchat}"

docker run --rm \
  --network "${STACK}_internal" \
  --env-file "$ENV_FILE" \
  --entrypoint docker/entrypoints/rails.sh \
  "$IMAGE" \
  bundle exec rails db:chatwoot_prepare
