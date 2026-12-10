# KzNet — notas do fork

Leia junto com o CLAUDE.md. Este arquivo descreve as personalizações da KzNet neste fork e o que falta fazer.

## Branches
- `feat/distribuicao-automatica` — distribuição automática + pausas
- `feat/softphone` — inclui o branch acima + ramal no navegador.
- `feat/chat-interno` — inclui o `feat/softphone` + chat interno + atalho de pausa no topo da barra lateral. **É o branch a subir no teste agora.**

## Regras
- Edição **Community (CE)**. Não usar nem modificar `enterprise/` (licença comercial exige assinatura). Construir a imagem sem a pasta `enterprise/`, como o workflow FOSS oficial (`.github/workflows`).
- Specs Ruby das funcionalidades novas: rodam com `deploy/kznet/specs.sh` (edição CE, ambiente isolado). Front-end: lint, vitest e `vite build` passaram.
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
- Webhooks (Ajustes Gerais → Webhooks): Nova Chamada, Tocando, Atendida, Desligou, Perdida, Gravação Disponível. Eventos JSON: call.incoming/ringing/answered/hangup/recording, todos com call_id, sip_id do ramal, from/to e timestamp; vêm repetidos por perna da ligação. O Chatwoot recebe em `https://<domínio>/webhooks/voip?token=<token da conta>` (endereço em Configurações → Integração → Telefone) grava no log só o nome do evento; `call.recording` (recording_url + transcription) é ligado ao CallLog pelo ramal, número e horário e vira nota privada na conversa. O link da VMix não tem autenticação nem expira.

## Próximos passos
1. Subir o teste no Swarm (depois de testado, o mesmo processo será repetido num servidor de produção — então deixar o deploy reproduzível: stack file, Dockerfile/script de build e passo a passo versionados no repositório em `deploy/kznet/`, sem segredos): build da imagem CE a partir de `feat/softphone`; stack com rails, sidekiq, postgres (com pgvector), redis; HTTPS no subdomínio de teste; variáveis acima. **Feito em 2026-12-09:** `deploy/kznet/` (veja o README de lá), no ar em https://kzchat2.kznet.com.br.
2. ~~Rodar migrations e os specs novos e corrigir o que falhar.~~ Feito em 2026-12-09: migrations aplicadas no teste; `spec/services/auto_assignment`, `spec/jobs/auto_assignment`, `spec/models/concerns/inbox_assignment_settings_spec.rb`, `spec/models/agent_pause_spec.rb`, `spec/services/agent_pauses`, `spec/services/call_logs` e `spec/controllers/api/v1/accounts/{agent_pauses,pause_reasons,sip_credentials,call_logs}_controller_spec.rb` passam (123 exemplos). As 6 falhas iniciais eram dos próprios specs. Instáveis herdados do Chatwoot, não relacionados ao fork: `spec/models/conversation_spec.rb:1175` (falha sempre neste servidor, também no código original) e `spec/services/auto_assignment/rate_limiter_spec.rb:149` (TTL do Redis, falha de vez em quando).
3. Feitos depois: barra do atendente (Pausar/Telefone/Chat) (telefone em janela flutuante; chat interno em painel que abre sob o botão Chat e fecha ao clicar fora ou trocar de tela, com contador de não lidas pulsando quando chega mensagem), relatório de ligações, horário de atendimento e feriados por time, Aparência por conta (Configurações → Aparência).
4. Super admin em Configurações → Integração: E-mail (SMTP) da instalação e Backup das mídias (S3, job MediaBackup::RunJob a cada hora, só arquivos novos, mesma estrutura de pastas do volume storage).
5. Hubsoft por conta (Configurações → Integração → Hubsoft; painel na conversa com cliente/contratos/conexão, faturas com envio de boleto/PIX e desbloqueio em confiança registrado na conversa). API: POST /oauth/token (password grant, token 30 dias), GET /api/v1/integracao/cliente (busca telefone/cpf_cnpj, ultima_conexao=sim), GET /cliente/financeiro (busca id_cliente_servico, apenas_pendente=sim), POST /cliente/desbloqueio_confianca. Serviço selecionado na conversa: custom attribute `hubsoft_servico_id` (id_cliente_servico); o n8n grava com POST /api/v1/accounts/{conta}/conversations/{id}/custom_attributes {"custom_attributes":{"hubsoft_servico_id":ID},"merge":true}.
6. Layout inspirado na ChatMix: barra de ícones à direita da conversa (Contato, e com Hubsoft: Cliente, Financeiro, Suporte, Rede; aba salva em `uiSettings.conversation_side_tab`), tempo decorrido e protocolo no cabeçalho (protocolo = custom attribute `protocolo` se o n8n gravar, senão AAAAMMDD + número da conversa com 8 dígitos), abas da lista Andamento/Espera/Automação/Todos (Automação = status pendente de todos). Financeiro: enviar boleto/PIX/QR (imagem)/PDF, copiar PIX e linha digitável, promessa de pagamento (= desbloqueio em confiança). Suporte: abrir atendimento no Hubsoft (POST /atendimento, tipo de GET /configuracao/tipo_atendimento, opção de abrir OS) com protocolo registrado na conversa e histórico (GET /cliente/atendimento).
7. Copiloto de IA por conta (Configurações → Integração → Copiloto de IA): grava a chave na integração OpenAI do Chatwoot (Captain tasks da CE: reescrever, corrigir, resumir, sugerir), sugestão automática acima do campo de mensagem quando o cliente escreve (Usar/Dispensar, uma chamada por mensagem do cliente) e instruções extras somadas ao prompt da sugestão. Só OpenAI (endpoint da instalação em CAPTAIN_OPEN_AI_ENDPOINT).
8. WhatsApp não oficial (QR Code) com Evolution Go: novo canal "WhatsApp (QR Code)" (cria caixa API + instância no Evolution Go; QR e status em Configurações da caixa). Tabela `evolution_go_connections`; webhook `/webhooks/evolution_go?token=`; eventos MESSAGE e CONNECTION (só conversas 1:1). Modo híbrido no canal oficial (Cloud API): coluna `channel_whatsapp.hybrid_transport_inbox_id`; toda mensagem de sessão (atendente, API/n8n, automações) sai pelo não oficial, modelos pela oficial; o eco da coexistência (smb_message_echoes) é casado com a mensagem (mesma conversa, mesmo texto, 10 min) e não duplica; se o não oficial falhar, sai pela oficial dentro da janela de 24h; enquanto é transporte, a caixa não oficial ignora o que recebe. Container `evolution-go` no stack.
9. Pendentes: aparência da tela de login (nível instalação), reiniciar ONU, CRM, transcrição de áudio.

## Chat interno (branch `feat/chat-interno`)
- Canal geral da conta, grupos e conversas privadas; anexos, lido/não lido, compartilhar conversa pelo número, digitando…, online pelo status do atendente, botão de ligar pro ramal do colega (usa o softphone).
- Tabelas `internal_chat_rooms`, `internal_chat_members`, `internal_chat_messages`; API em `/api/v1/accounts/:id/internal_chat/rooms`; eventos ActionCable `internal_chat.*`.
- Specs: `spec/controllers/api/v1/accounts/internal_chat/` e `app/javascript/dashboard/helper/specs/useInternalChat.spec.js` — ainda não rodaram no Ruby.
- Fase 2 pendente: compartilhamento de tela (WebRTC + servidor TURN).

