#!/bin/sh
# Constrói a imagem Community (CE) a partir de um commit do repositório, como o
# workflow oficial .github/workflows/publish_foss_docker.yml: remove enterprise/
# e spec/enterprise/ e marca CW_EDITION="ce". O repositório local não é alterado.
#
# Uso: ./build.sh [ref]   (padrão: HEAD)
# Gera: kznet/chatwoot:<sha curto>, kznet/zapo-gateway:<sha curto> e kznet/kzsign:<sha curto>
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

# Selfie da KzSign: o modelo do detector de rosto (MediaPipe, oficial do Google) vai dentro da
# imagem e é servido pelo próprio KzChat, para o celular do cliente não buscá-lo no Google.
# Só aceita o arquivo exato conferido no deploy de 24/12/2026 (229.746 bytes): se o Google trocar
# o modelo ou o download vier alterado, o build para e mostra o sha256 recebido.
FACE_MODEL_SHA256="b4578f35940bf5a1a655214a1cce5cab13eba73c1297cd78e1a04c2380b0152f"
FACE_MODEL_URL="https://storage.googleapis.com/mediapipe-models/face_detector/blaze_face_short_range/float16/1/blaze_face_short_range.tflite"
FACE_MODEL="$BUILD_DIR/public/kzsign/blaze_face_short_range.tflite"
mkdir -p "$(dirname "$FACE_MODEL")"
curl -fsSL --retry 3 -o "$FACE_MODEL" "$FACE_MODEL_URL"
FACE_MODEL_RECEIVED="$(sha256sum "$FACE_MODEL" | cut -d' ' -f1)"
if [ "$FACE_MODEL_RECEIVED" != "$FACE_MODEL_SHA256" ]; then
  echo "Modelo do detector de rosto diferente do conferido: sha256 $FACE_MODEL_RECEIVED" >&2
  exit 1
fi
echo "Modelo do detector de rosto conferido: sha256 $FACE_MODEL_RECEIVED"

docker build -f "$BUILD_DIR/docker/Dockerfile" -t "$IMAGE" "$BUILD_DIR"
echo "Imagem pronta: $IMAGE"

# Motor Zapo do WhatsApp QR Code: gateway HTTP em volta da biblioteca zapo-js
ZAPO_IMAGE="kznet/zapo-gateway:$SHA"
docker build -t "$ZAPO_IMAGE" "$BUILD_DIR/deploy/kznet/zapo-gateway"
echo "Imagem pronta: $ZAPO_IMAGE"

# KzSign: preenche os termos .docx e lacra os PDFs com o A1 (pyHanko + LibreOffice)
KZSIGN_IMAGE="kznet/kzsign:$SHA"
docker build -t "$KZSIGN_IMAGE" "$BUILD_DIR/deploy/kznet/kzsign"
echo "Imagem pronta: $KZSIGN_IMAGE"
