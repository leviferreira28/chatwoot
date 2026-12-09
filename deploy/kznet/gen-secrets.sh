#!/bin/sh
# Gera o arquivo de ambiente com segredos aleatórios. Nunca imprime os valores
# e não sobrescreve um arquivo existente (trocar segredos quebra o banco e os
# dados criptografados).
#
# Uso: ./gen-secrets.sh <dominio> [arquivo]
# Ex.: ./gen-secrets.sh kzchat2.kznet.com.br
set -eu

DOMAIN="${1:?informe o domínio, ex.: kzchat2.kznet.com.br}"
ENV_FILE="${2:-/etc/kzchat/kzchat.env}"
TEMPLATE="$(dirname "$0")/env.example"

if [ -e "$ENV_FILE" ]; then
  echo "$ENV_FILE já existe; nada foi alterado." >&2
  exit 1
fi

umask 077
mkdir -p "$(dirname "$ENV_FILE")"

TMP_FILE="$ENV_FILE.tmp"
sed "s/__DOMAIN__/$DOMAIN/g" "$TEMPLATE" > "$TMP_FILE"

while grep -q '__GENERATE__' "$TMP_FILE"; do
  SECRET="$(openssl rand -hex 32)"
  sed -i "0,/__GENERATE__/s//$SECRET/" "$TMP_FILE"
done

mv "$TMP_FILE" "$ENV_FILE"
chmod 600 "$ENV_FILE"
echo "Criado $ENV_FILE (permissão 600). Revise SMTP e VOIP_* antes do deploy."
