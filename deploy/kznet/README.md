# Deploy do Chatwoot CE da KzNet (Docker Swarm)

Passo a passo reproduzível para subir este fork (edição Community, sem `enterprise/`) num servidor com Docker Swarm. Nenhum segredo fica no repositório: eles são gerados no servidor em `/etc/kzchat/kzchat.env`.

| Arquivo | Função |
|---|---|
| `build.sh` | Constrói `kznet/chatwoot:<sha>` a partir de um commit, sem `enterprise/` (como o workflow FOSS oficial). |
| `env.example` | Modelo das variáveis; `gen-secrets.sh` gera o arquivo real. |
| `gen-secrets.sh` | Cria `/etc/kzchat/kzchat.env` (600) com segredos aleatórios. Não sobrescreve. |
| `stack.yml` | Stack `kzchat`: rails, sidekiq, postgres (pgvector), redis. |
| `traefik.yml` | Traefik com Let's Encrypt, para servidores sem proxy. |
| `migrate.sh` | Roda `rails db:chatwoot_prepare` num container avulso. |
| `deploy.sh` | Sobe/atualiza a stack: banco → migrations → aplicação. |
| `specs.sh` | Roda RSpec/RuboCop na edição CE num ambiente de teste isolado (veja "Testes"). |
| `kzsign/` | Serviço interno da KzSign (preenche os termos `.docx` e lacra os PDFs com o A1). `build.sh` gera `kznet/kzsign:<sha>`; testes: `docker run --rm kznet/kzsign:<sha> python -m unittest discover -s test`. |

## Pré-requisitos

- Docker com Swarm ativo (`docker swarm init`), ~4 GB de RAM livres para a stack e ~15 GB de disco para o build.
- Registro DNS do domínio apontando para o servidor. Com o proxy da Cloudflare (nuvem laranja), use SSL/TLS **Full** ou, de preferência, **Full (strict)** depois que o certificado do Let's Encrypt for emitido; em *Flexible* o redirecionamento para HTTPS entra em loop. Se a emissão do certificado falhar (`docker service logs` do Traefik), confira se alguma regra da Cloudflare (como *Always Use HTTPS*) está impedindo que `http://<dominio>/.well-known/acme-challenge/` chegue à porta 80 do servidor.
- Portas 80 e 443 livres para o Traefik (ou um Traefik existente; veja abaixo).
- Clone do repositório no servidor, no branch a implantar.

## Primeira instalação

```sh
cd deploy/kznet

# 1. Proxy (pule se for usar um Traefik já existente)
docker network create --driver overlay traefik_public
ACME_EMAIL=<email-para-o-lets-encrypt> docker stack deploy -c traefik.yml traefik

# 2. Imagem (15–25 min)
./build.sh feat/softphone          # imprime a tag, ex.: kznet/chatwoot:e220c42dc

# 3. Segredos
./gen-secrets.sh <dominio>         # revise SMTP_* e VOIP_* em /etc/kzchat/kzchat.env

# 4. Banco, migrations e aplicação
./deploy.sh kznet/chatwoot:<sha>
```

Depois, abra `https://<dominio>` e crie a conta de administrador no assistente de instalação.

## Usar um Traefik já existente

A stack só precisa de um Traefik v3 com o provider `swarm`, os entrypoints `web`/`websecure`, o resolver `letsencrypt` e acesso à rede `traefik_public`. Para um Traefik que já está no ar, crie a rede e acrescente ao serviço dele o provider e o socket, mantendo os argumentos que ele já tem:

```sh
docker network create --driver overlay traefik_public
docker service inspect <servico_traefik> --format '{{json .Spec.TaskTemplate.ContainerSpec.Args}}'   # anote os atuais
docker service update \
  --network-add traefik_public \
  --mount-add type=bind,source=/var/run/docker.sock,target=/var/run/docker.sock,readonly \
  --args "<argumentos atuais> --providers.swarm.endpoint=unix:///var/run/docker.sock --providers.swarm.exposedByDefault=false --providers.swarm.network=traefik_public" \
  <servico_traefik>
```

Se esse Traefik vem de um compose, aplique a mesma mudança no arquivo dele; senão ela se perde no próximo `docker stack deploy`.

## Atualizar

```sh
git pull
./build.sh <branch-ou-commit>
./deploy.sh kznet/chatwoot:<novo-sha>   # migra com a imagem nova antes de trocar rails e sidekiq
```

## WhatsApp não oficial (QR Code)

A stack sobe dois motores, só na rede interna:

- `evolution-go` (imagem `evoapicloud/evolution-go:0.7.3`; troque com `EVOLUTION_GO_IMAGE`),
  que cria sozinho os bancos `evogo_auth` e `evogo_users` no mesmo postgres;
- `evolution-api` (imagem `evoapicloud/evolution-api:v2.3.8`; troque com
  `EVOLUTION_API_IMAGE`), com as tabelas no schema `evolution_api` do banco `postgres`.

Na primeira vez, o `deploy.sh` acrescenta ao arquivo de ambiente as URLs e chaves
aleatórias dos dois; não é preciso editar nada. Para usar outro servidor, o super admin
cadastra em Configurações → Integração → WhatsApp QR Code (servidores), que tem
prioridade sobre essas variáveis.

## Voltar uma versão

```sh
./deploy.sh kznet/chatwoot:<sha-anterior>
```

Migrations não são desfeitas. Se a versão nova alterou o banco de forma incompatível, restaure o backup.

## Backup

```sh
docker exec $(docker ps -qf name=kzchat_postgres) pg_dump -U postgres -Fc chatwoot_production > kzchat-$(date +%F).dump
```

Os backups feitos antes de cada deploy ficam em `/root/backups/`, e a cópia dos logs dos containers (rails, sidekiq, zapo-gateway, kzsign) em `/root/backups/logs/<serviço>-<data-hora>-before-<commit>.log.gz`, com permissão 600. Depois de cada deploy, mantenha só os 10 mais recentes de cada banco e de cada serviço:

```sh
./prune-backups.sh   # KEEP=10 e BACKUP_DIR=/root/backups por padrão
```

Guarde também `/etc/kzchat/kzchat.env`: sem `ACTIVE_RECORD_ENCRYPTION_*` os dados criptografados (como senhas de ramal) não podem ser lidos. Os anexos ficam no volume `kzchat_storage`.

## Testes

`specs.sh` roda comandos de teste numa cópia do repositório sem `enterprise/`, como o workflow `run_foss_spec.yml`. Usa containers comuns, fora do Swarm e sem tocar na stack `kzchat`: `kzspecs-pg` (pgvector pg16 em memória), `kzspecs-redis` e a imagem `kzspecs-ruby`. Na primeira vez cria tudo e carrega o schema (alguns minutos); as gems ficam no volume `kzspecs_gems`.

```sh
./specs.sh 'bundle exec rspec spec/services/call_logs'
./specs.sh 'bundle exec rubocop app/services/call_logs'

# desligar
docker rm -f kzspecs-pg kzspecs-redis && docker network rm kzspecs
```

## Diagnóstico

```sh
docker stack ps kzchat --no-trunc
docker service logs -f kzchat_rails
docker service logs -f kzchat_sidekiq
```
