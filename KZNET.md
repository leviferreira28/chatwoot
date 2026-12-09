# KzNet — notas do fork

Leia junto com o CLAUDE.md. Este arquivo descreve as personalizações da KzNet neste fork e o que falta fazer.

## Branches
- `feat/distribuicao-automatica` — distribuição automática + pausas
- `feat/softphone` — inclui o branch acima + ramal no navegador. É o branch a subir no teste.

## Regras
- Edição **Community (CE)**. Não usar nem modificar `enterprise/` (licença comercial exige assinatura). Construir a imagem sem a pasta `enterprise/`, como o workflow FOSS oficial (`.github/workflows`).
- Os specs Ruby das funcionalidades novas **nunca rodaram** (o ambiente onde foram escritos não tinha RubyGems). Front-end: lint, vitest e `vite build` passaram.
- O servidor de teste (`chatwoot`) roda **Docker Swarm** dedicado a este teste, sem serviços em produção.
- Segredos (senhas do banco, `SECRET_KEY_BASE`, `ACTIVE_RECORD_ENCRYPTION_*`, senhas de ramal) são gerados no servidor e guardados como secrets do Swarm ou em `.env` fora do git. Nunca imprimir nem commitar.

## Funcionalidades
1. **Distribuição automática** (inbox → Colaboradores → Atribuição automática, caminho assignment v2): `max_assignment_limit`, `distribution_mode` (`round_robin` | `score`: 1 ponto por conversa aberta, 2 por resolvida hoje, empate aleatório), `response_timeout_minutes` (sem resposta pública → volta pra fila e prefere outro atendente), `consecutive_assignment_limit`.
   Código: `app/models/concerns/inbox_assignment_settings.rb`, `app/services/auto_assignment/{score_selector,response_timeout,consecutive_assignment_tracker}.rb`, `app/jobs/auto_assignment/response_timeout_job.rb`.
2. **Pausas com auditoria**: motivos (Configurações → Motivos de pausa), overlay com cronômetro, relatório (Relatórios → Pausas) com em pausa agora, resumo, histórico e CSV. Pausa coloca o atendente como `busy`. Registros imutáveis. Tabelas `pause_reasons`, `agent_pauses`.
3. **Softphone** (JsSIP 3.14.0): discar, atender, recusar, mudo, espera, DTMF, transferir; identifica o cliente pelos últimos 8 dígitos; botão de ligar no painel do contato; registro da ligação como atividade na conversa. Tabela `agent_sip_credentials` (senha com `encrypts`). Cada atendente cadastra em Perfil → Ramal telefônico. Requer HTTPS.
   Variáveis: `VOIP_WEBSOCKET_URL=wss://core.vmixvoip.com.br/ws`, `VOIP_SIP_DOMAIN=core.vmixvoip.com.br`, `VOIP_DIAL_STRIP_PREFIX=55` (confirmar com a VMix se discam sem 55).

## PABX VMix VoIP
- Ramais têm usuário SIP/UDP (`<tenant>_<ramal>`) e WebRTC (`<tenant>_<ramal>_wss`). O WSS aceita conexão de outra origem (testado).
- Webhooks (Ajustes Gerais → Webhooks): Nova Chamada, Tocando, Atendida, Desligou, Perdida, Gravação Disponível. Formato do corpo ainda desconhecido — capturar antes de integrar.

## Próximos passos
1. Subir o teste no Swarm (depois de testado, o mesmo processo será repetido num servidor de produção — então deixar o deploy reproduzível: stack file, Dockerfile/script de build e passo a passo versionados no repositório em `deploy/kznet/`, sem segredos): build da imagem CE a partir de `feat/softphone`; stack com rails, sidekiq, postgres (com pgvector), redis; HTTPS no subdomínio de teste; variáveis acima.
2. Rodar migrations e os specs novos (`spec/services/auto_assignment`, `spec/models/concerns/inbox_assignment_settings_spec.rb`, `spec/models/agent_pause_spec.rb`, `spec/services/agent_pauses`, `spec/services/call_logs`, `spec/controllers/api/v1/accounts/{agent_pauses,pause_reasons,sip_credentials,call_logs}_controller_spec.rb`) e corrigir o que falhar.
3. Pendentes: copiloto de IA por ticket, integração Hubsoft (Dashboard App), chat interno, webhook da VMix para gravações.
