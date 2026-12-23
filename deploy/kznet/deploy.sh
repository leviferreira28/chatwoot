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

# The stack's unofficial WhatsApp engines get their server keys once, here, so an older
# env file needs no manual edit. Rails reads the same variables.
ensure_engine_env() {
  if ! grep -q "^$2=" "$ENV_FILE"; then
    printf '\n%s=%s\n%s=%s\n' "$1" "$3" "$2" "$(openssl rand -hex 32)" >> "$ENV_FILE"
    echo "Chave $2 criada em $ENV_FILE."
  fi
}
ensure_engine_env EVOLUTION_GO_URL EVOLUTION_GO_API_KEY http://evolution-go:8080
ensure_engine_env EVOLUTION_API_URL EVOLUTION_API_KEY http://evolution-api:8080
ensure_engine_env ZAPO_URL ZAPO_API_KEY http://zapo-gateway:8080
ensure_engine_env KZSIGN_URL KZSIGN_API_KEY http://kzsign:8080

CHATWOOT_DOMAIN="$(read_env CHATWOOT_DOMAIN)"
# Postgres and redis get only their passwords, so other edits to ENV_FILE don't restart them
POSTGRES_PASSWORD="$(read_env POSTGRES_PASSWORD)"
REDIS_PASSWORD="$(read_env REDIS_PASSWORD)"
# The unofficial WhatsApp engines share their server keys with rails/sidekiq
EVOLUTION_GO_API_KEY="$(read_env EVOLUTION_GO_API_KEY)"
EVOLUTION_API_KEY="$(read_env EVOLUTION_API_KEY)"
ZAPO_API_KEY="$(read_env ZAPO_API_KEY)"
KZSIGN_API_KEY="$(read_env KZSIGN_API_KEY)"
# build.sh gera o gateway do Zapo com o mesmo sha da imagem do Chatwoot
ZAPO_IMAGE="${ZAPO_IMAGE:-$(printf '%s' "$IMAGE" | sed 's#/chatwoot:#/zapo-gateway:#')}"
# e o serviço de documentos da Assinatura KzChat também
KZSIGN_IMAGE="${KZSIGN_IMAGE:-$(printf '%s' "$IMAGE" | sed 's#/chatwoot:#/kzsign:#')}"
export IMAGE ENV_FILE CHATWOOT_DOMAIN POSTGRES_PASSWORD REDIS_PASSWORD EVOLUTION_GO_API_KEY EVOLUTION_API_KEY ZAPO_API_KEY ZAPO_IMAGE \
  KZSIGN_API_KEY KZSIGN_IMAGE

if ! docker service inspect "${STACK}_postgres" >/dev/null 2>&1; then
  echo "Primeira implantação: subindo só postgres e redis."
  APP_REPLICAS=0 docker stack deploy --detach=false -c "$DIR/stack.yml" "$STACK"
fi

"$DIR/migrate.sh" "$IMAGE"

APP_REPLICAS=1 docker stack deploy --detach=false -c "$DIR/stack.yml" "$STACK"

# Os containers parados das versões anteriores de rails, sidekiq, zapo-gateway e kzsign guardam os
# logs delas, com dados de clientes: saem quando a versão nova está no ar. As imagens ficam,
# então voltar de versão continua possível; um container parado desta versão (uma falha a
# investigar) e os dos outros serviços (Evolution, postgres, redis) não são tocados.
for service in rails sidekiq zapo-gateway kzsign; do
  docker ps -a --filter "label=com.docker.swarm.service.name=${STACK}_${service}" --filter status=exited \
    --format '{{.ID}} {{.Image}}' | while read -r id image; do
    case "$image" in
      "$IMAGE" | "$IMAGE"@* | "$ZAPO_IMAGE" | "$ZAPO_IMAGE"@* | "$KZSIGN_IMAGE" | "$KZSIGN_IMAGE"@*) ;;
      *) docker rm "$id" >/dev/null && echo "Container parado removido: $service $id ($image)" || echo "Não removi $id ($image)" ;;
    esac
  done
done

echo "Stack $STACK em $IMAGE: https://$CHATWOOT_DOMAIN"
