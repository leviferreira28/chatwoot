#!/bin/sh
# Constrói a imagem Community (CE) a partir de um commit do repositório, como o
# workflow oficial .github/workflows/publish_foss_docker.yml: remove enterprise/
# e spec/enterprise/ e marca CW_EDITION="ce". O repositório local não é alterado.
#
# Uso: ./build.sh [ref]   (padrão: HEAD)
# Gera: kznet/chatwoot:<sha curto>
set -eu

REF="${1:-HEAD}"
REPO_DIR="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
SHA="$(git -C "$REPO_DIR" rev-parse --short=9 "$REF^{commit}")"
IMAGE="kznet/chatwoot:$SHA"

BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "$BUILD_DIR"' EXIT

# Clone completo: o Dockerfile usa `git rev-parse HEAD` para gerar /app/.git_sha.
git clone --quiet --no-local --no-checkout "$REPO_DIR" "$BUILD_DIR"
git -C "$BUILD_DIR" checkout --quiet --detach "$SHA"
rm -rf "$BUILD_DIR/enterprise" "$BUILD_DIR/spec/enterprise"
printf '\nENV CW_EDITION="ce"' >> "$BUILD_DIR/docker/Dockerfile"

docker build -f "$BUILD_DIR/docker/Dockerfile" -t "$IMAGE" "$BUILD_DIR"
echo "Imagem pronta: $IMAGE"
