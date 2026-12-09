#!/bin/sh
# Roda comandos de teste (RSpec, RuboCop) na edição CE, num ambiente isolado da
# stack kzchat: containers comuns (fora do Swarm) com pgvector pg16 em memória e
# redis, como o workflow .github/workflows/run_foss_spec.yml. Na primeira vez cria
# a imagem kzspecs-ruby, os containers e o banco de teste.
#
# Uso:  ./specs.sh 'bundle exec rspec spec/services/call_logs'
# Para desligar: docker rm -f kzspecs-pg kzspecs-redis && docker network rm kzspecs
set -eu

REPO_DIR="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
WORK_DIR="${SPECS_WORK_DIR:-/root/kzspecs/src}"
RUBY_VERSION="$(cat "$REPO_DIR/.ruby-version")"

if ! docker image inspect kzspecs-ruby >/dev/null 2>&1; then
  docker build -t kzspecs-ruby - <<EOF
FROM ruby:$RUBY_VERSION-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends nodejs libvips42 postgresql-client rsync && rm -rf /var/lib/apt/lists/* \\
  && gem install bundler -v 2.5.16
EOF
fi

docker network inspect kzspecs >/dev/null 2>&1 || docker network create kzspecs >/dev/null
docker container inspect kzspecs-redis >/dev/null 2>&1 || docker run -d --name kzspecs-redis --network kzspecs redis:7-alpine >/dev/null

NEW_DATABASE=false
if ! docker container inspect kzspecs-pg >/dev/null 2>&1; then
  docker run -d --name kzspecs-pg --network kzspecs -e POSTGRES_HOST_AUTH_METHOD=trust \
    --mount type=tmpfs,destination=/var/lib/postgresql/data pgvector/pgvector:pg16 >/dev/null
  NEW_DATABASE=true
fi

# Cópia do repositório sem enterprise/, como no workflow FOSS
mkdir -p "$WORK_DIR"
docker run --rm -v "$REPO_DIR":/repo:ro -v "$WORK_DIR":/work kzspecs-ruby \
  rsync -a --delete --exclude .git --exclude node_modules --exclude tmp --exclude log \
  --exclude enterprise --exclude spec/enterprise /repo/ /work/

SETUP='bundle install --quiet'
if [ "$NEW_DATABASE" = true ]; then
  SETUP="$SETUP && until pg_isready -q -h kzspecs-pg; do sleep 1; done"
  SETUP="$SETUP && bundle exec rake db:create db:schema:load >/dev/null"
fi

exec docker run --rm --network kzspecs \
  -v "$WORK_DIR":/app -v kzspecs_gems:/usr/local/bundle -w /app \
  -e RAILS_ENV=test -e POSTGRES_HOST=kzspecs-pg -e REDIS_URL=redis://kzspecs-redis:6379 \
  -e NODE_OPTIONS=--openssl-legacy-provider \
  kzspecs-ruby sh -c "$SETUP && $*"
