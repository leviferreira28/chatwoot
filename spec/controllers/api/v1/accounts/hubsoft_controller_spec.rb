require 'rails_helper'

RSpec.describe 'HubSoft API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account, phone_number: '+5575992511474') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }
  let(:base) { 'https://api.kznet.hubsoft.com.br' }
  let(:url) { "/api/v1/accounts/#{account.id}/hubsoft" }
  let(:customer) do
    {
      id_cliente: 10, codigo_cliente: 77, nome_razaosocial: 'Maria Silva', cpf_cnpj: '123.456.789-00', telefone_primario: '75992511474',
      data_nascimento: '1990-05-20', nome_mae: 'Ana Silva', nome_pai: nil,
      servicos: [{ id_cliente_servico: 11_000, nome: 'Fibra 500', valor: 99.9, status: 'Serviço Habilitado', status_prefixo: 'servico_habilitado',
                   login: 'maria', senha: 's3nh4', endereco_instalacao: { completo: 'Rua A, 1 - Centro' },
                   pacotes: [{ id_pacote: 4, descricao: 'Pacote Play', valor: '40' }],
                   ultima_conexao: { conectado: true, status_txt_resumido: 'CONECTADO HÁ 2 DIAS', ultimo_ipv4: '189.1.1.1' } }]
    }
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    account.create_hubsoft_setting!(base_url: base, client_id: '89', client_secret: 'secret', username: 'api@kznet', password: 'pass')
    stub_request(:post, "#{base}/oauth/token").to_return(status: 200, body: { access_token: 'tok', expires_in: 2_592_000 }.to_json,
                                                         headers: { 'Content-Type' => 'application/json' })
  end

  it 'finds the customer of the conversation contact by phone, without the country code' do
    search = stub_request(:get, "#{base}/api/v1/integracao/cliente")
             .with(query: hash_including(busca: 'telefone', termo_busca: '75992511474'), headers: { 'Authorization' => 'Bearer tok' })
             .to_return(status: 200, body: { status: 'success', clientes: [customer] }.to_json, headers: { 'Content-Type' => 'application/json' })
    older_number = stub_request(:get, "#{base}/api/v1/integracao/cliente")
                   .with(query: hash_including(busca: 'telefone', termo_busca: '7592511474'))
                   .to_return(status: 200, body: { status: 'success', clientes: [customer] }.to_json,
                              headers: { 'Content-Type' => 'application/json' })

    get "#{url}/customers", params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    expect(search).to have_been_requested
    expect(older_number).to have_been_requested
    expect(response.parsed_body['payload'].size).to eq(1)
    service = response.parsed_body['payload'].first['services'].first
    expect(service).to include('id' => 11_000, 'plan' => 'Fibra 500', 'connected' => true, 'address' => 'Rua A, 1 - Centro',
                               'packages' => [{ 'name' => 'Pacote Play', 'price' => '40' }])
    expect(response.body).not_to include('s3nh4')
    expect(response.parsed_body['payload'].first['identity'])
      .to eq('birth_date' => '1990-05-20', 'document' => '123.456.789-00', 'mother_name' => 'Ana Silva')
  end

  it 'searches by the CPF saved on the contact' do
    contact.update!(custom_attributes: { cpf: '123.456.789-00' })
    search = stub_request(:get, "#{base}/api/v1/integracao/cliente")
             .with(query: hash_including(busca: 'cpf_cnpj', termo_busca: '12345678900'))
             .to_return(status: 200, body: { clientes: [] }.to_json, headers: { 'Content-Type' => 'application/json' })

    get "#{url}/customers", params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    expect(search).to have_been_requested
  end

  it 'finds the customer by the service the bot selected in the conversation' do
    conversation.update!(custom_attributes: { hubsoft_servico_id: 11_000 })
    search = stub_request(:get, "#{base}/api/v1/integracao/cliente")
             .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000'))
             .to_return(status: 200, body: { clientes: [customer] }.to_json, headers: { 'Content-Type' => 'application/json' })

    get "#{url}/customers", params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    expect(search).to have_been_requested
  end

  it 'lists the open invoices of a service' do
    stub_request(:get, "#{base}/api/v1/integracao/cliente/financeiro")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000', apenas_pendente: 'sim'))
      .to_return(status: 200, body: { faturas: [{ id_fatura: 5, status: 'vencido', valor: 99.9, data_vencimento: '2026-12-10',
                                                  linha_digitavel: '7569', pix_copia_cola: '000201', link: 'https://boleto' }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })

    get "#{url}/invoices", params: { service_id: 11_000 }, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['payload']).to eq([{ 'id' => 5, 'status' => 'vencido', 'amount' => 99.9, 'due_date' => '2026-12-10',
                                                     'barcode' => '7569', 'pix' => '000201', 'link' => 'https://boleto' }])
  end

  it 'unlocks in trust and records it in the conversation' do
    stub_request(:post, "#{base}/api/v1/integracao/cliente/desbloqueio_confianca")
      .with(body: { id_cliente_servico: '11000', dias_desbloqueio: '2' }.to_json)
      .to_return(status: 200, body: { status: 'success', msg: 'Desbloqueio realizado até 12/12/2026' }.to_json,
                 headers: { 'Content-Type' => 'application/json' })

    post "#{url}/trust_unlock", params: { service_id: 11_000, days: 2, conversation_id: conversation.display_id },
                                headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['message']).to eq('Desbloqueio realizado até 12/12/2026')
    expect(conversation.messages.activity.last.content).to include('Desbloqueio realizado até 12/12/2026')
  end

  it 'keeps a resolved attendance read-only until it is reopened' do
    unlock = stub_request(:post, "#{base}/api/v1/integracao/cliente/desbloqueio_confianca")
             .to_return(status: 200, body: { status: 'success', msg: 'ok' }.to_json, headers: { 'Content-Type' => 'application/json' })
    conversation.update!(status: :resolved)

    post "#{url}/trust_unlock", params: { service_id: 11_000, days: 2, conversation_id: conversation.display_id },
                                headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq(I18n.t('conversations.errors.resolved_read_only'))
    expect(unlock).not_to have_been_requested

    conversation.update!(status: :open)
    post "#{url}/trust_unlock", params: { service_id: 11_000, days: 2, conversation_id: conversation.display_id },
                                headers: agent.create_new_auth_token, as: :json
    expect(unlock).to have_been_requested
  end

  it 'shows the HubSoft error message' do
    stub_request(:post, "#{base}/api/v1/integracao/cliente/desbloqueio_confianca")
      .to_return(status: 200, body: { status: 'error', msg: 'Dias acima do permitido' }.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{url}/trust_unlock", params: { service_id: 11_000, days: 3 }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq('Dias acima do permitido')
  end

  it 'limits trust unlock days to the most set in the HubSoft settings' do
    post "#{url}/trust_unlock", params: { service_id: 11_000, days: 4 }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to include('3')

    account.hubsoft_setting.update!(max_promise_days: '5')
    get "#{url}/status", headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('enabled' => true, 'max_promise_days' => 5)
  end

  it 'tells whether HubSoft is set up, even when it is not' do
    account.hubsoft_setting.destroy!

    get "#{url}/status", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('enabled' => false, 'max_promise_days' => nil, 'show_pppoe_password' => nil)
  end

  it 'lists the tickets of a service, newest first' do
    stub_request(:get, "#{base}/api/v1/integracao/cliente/atendimento")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000', apenas_pendente: 'nao', order_type: 'desc'))
      .to_return(status: 200, body: { atendimentos: [{ id_atendimento: 300, protocolo: '2018111610', tipo_atendimento: 'SAC',
                                                       status: 'Aguardando Análise', data_cadastro: '16/11/2018',
                                                       descricao_abertura: 'Sem internet', descricao_fechamento: 'Cabo trocado',
                                                       ordens_servico: [{ numero_ordem_servico: '320',
                                                                          status: 'aguardando_agendamento' }] }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })

    get "#{url}/tickets", params: { service_id: 11_000 }, headers: agent.create_new_auth_token, as: :json

    ticket = response.parsed_body['payload'].first
    expect(ticket).to include('protocol' => '2018111610', 'type' => 'SAC', 'status' => 'Aguardando Análise',
                              'description' => 'Sem internet', 'closing_description' => 'Cabo trocado')
    expect(ticket['orders']).to eq([{ 'number' => '320', 'status' => 'aguardando_agendamento' }])
  end

  it 'lists only the tickets HubSoft keeps pending when asked for the open ones' do
    stub_request(:get, "#{base}/api/v1/integracao/cliente/atendimento")
      .with(query: hash_including(termo_busca: '11000', apenas_pendente: 'sim'))
      .to_return(status: 200, body: { atendimentos: [{ id_atendimento: 301, protocolo: '2026121401', status: 'Pendente' }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })

    get "#{url}/tickets", params: { service_id: 11_000, open: true }, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['payload'].pluck('protocol')).to eq(['2026121401'])
  end

  it 'lists the ticket types' do
    stub_request(:get, "#{base}/api/v1/integracao/configuracao/tipo_atendimento")
      .to_return(status: 200, body: { tipos_atendimento: [{ id_tipo_atendimento: 109, descricao: 'SEM ACESSO A INTERNET' }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })

    get "#{url}/ticket_types", headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['payload']).to eq([{ 'id' => 109, 'name' => 'SEM ACESSO A INTERNET' }])
  end

  def stub_ticket_checks(pending: [])
    stub_request(:get, "#{base}/api/v1/integracao/configuracao/tipo_atendimento")
      .to_return(status: 200, body: { tipos_atendimento: [{ id_tipo_atendimento: 109, descricao: 'SEM ACESSO A INTERNET' }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    stub_request(:get, "#{base}/api/v1/integracao/cliente/atendimento")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000', apenas_pendente: 'sim'))
      .to_return(status: 200, body: { status: 'success', atendimentos: pending }.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  it 'opens a ticket with a service order for the conversation contact and records the protocol' do
    contact.update!(name: 'Maria Silva')
    stub_ticket_checks
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")
              .with(body: { id_cliente_servico: '11000', id_tipo_atendimento: 109, descricao: 'Sem internet desde ontem',
                            nome: 'Maria Silva', telefone: '75992511474', abrir_os: true }.to_json)
              .to_return(status: 200, body: { status: 'success', msg: 'Atendimento aberto. Protocolo: 2026120901',
                                              atendimento: { id_atendimento: 501, protocolo: '2026120901',
                                                             tipo_atendimento: 'SEM ACESSO A INTERNET' } }.to_json,
                         headers: { 'Content-Type' => 'application/json' })

    post "#{url}/create_ticket", params: { service_id: 11_000, ticket_type_id: 109, description: 'Sem internet desde ontem', open_order: true,
                                           conversation_id: conversation.display_id },
                                 headers: agent.create_new_auth_token, as: :json

    expect(request).to have_been_requested
    expect(response.parsed_body).to eq('message' => 'Atendimento aberto. Protocolo: 2026120901', 'protocol' => '2026120901', 'id' => 501)
    expect(conversation.messages.activity.last.content).to include('2026120901')
    record = { 'id' => 501, 'protocol' => '2026120901', 'type' => 'SEM ACESSO A INTERNET', 'open' => true }
    expect(conversation.reload.additional_attributes['hubsoft_ticket']).to eq(record)
  end

  it 'does not open a second ticket while one of the same type is pending on the service' do
    stub_ticket_checks(pending: [{ protocolo: '2026120801', tipo_atendimento: 'Sem acesso a internet' }])
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")

    post "#{url}/create_ticket",
         params: { service_id: 11_000, ticket_type_id: 109, description: 'Sem internet', conversation_id: conversation.display_id },
         headers: agent.create_new_auth_token, as: :json

    expect(request).not_to have_been_requested
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq('Ticket 2026120801 is already open for this reason')
  end

  it 'keeps the pending ticket of the same type as the record, without an error' do
    stub_ticket_checks(pending: [{ protocolo: '2026120801', tipo_atendimento: 'Sem acesso a internet' }])
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")

    post "#{url}/create_ticket", params: { service_id: 11_000, ticket_type_id: 109, description: 'Sem internet', closed: true, skip_pending: true,
                                           conversation_id: conversation.display_id },
                                 headers: agent.create_new_auth_token, as: :json

    expect(request).not_to have_been_requested
    expect(response.parsed_body).to include('protocol' => '2026120801', 'skipped' => true)
    expect(conversation.messages.activity.last.content).to include('2026120801')
    expect(conversation.reload.additional_attributes['hubsoft_ticket']['protocol']).to eq('2026120801')
  end

  it 'keeps a ticket of the same type opened today, already closed, instead of a second record' do
    stub_ticket_checks
    today = { protocolo: '2026122202', tipo_atendimento: 'SEM ACESSO A INTERNET', data_cadastro: Time.zone.now.strftime('%Y-%m-%d %H:%M:%S') }
    today_tickets = { atendimentos: [today] }.to_json
    stub_request(:get, "#{base}/api/v1/integracao/cliente/atendimento")
      .with(query: hash_including(apenas_pendente: 'nao'))
      .to_return(status: 200, body: today_tickets, headers: { 'Content-Type' => 'application/json' })
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")

    post "#{url}/create_ticket", params: { service_id: 11_000, ticket_type_id: 109, description: 'Sem internet', closed: true, skip_pending: true,
                                           conversation_id: conversation.display_id },
                                 headers: agent.create_new_auth_token, as: :json

    expect(request).not_to have_been_requested
    expect(response.parsed_body).to include('protocol' => '2026122202', 'skipped' => true)
  end

  it 'registers a ticket already closed, with the resolved status and no service order' do
    contact.update!(name: 'Maria Silva')
    stub_ticket_checks
    stub_request(:get, "#{base}/api/v1/integracao/configuracao/status_atendimento")
      .to_return(status: 200, body: { status_atendimento: [{ id_atendimento_status: 22, prefixo: 'pendente' },
                                                           { id_atendimento_status: 24, prefixo: 'resolvido' }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    closing = "Solução: orientado.\n#{I18n.t('hubsoft.ticket.closing_description', agent: agent.available_name)}"
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")
              .with(body: hash_including('id_atendimento_status' => 24, 'parametros_fechamento' => { 'descricao_fechamento' => closing }))
              .to_return(status: 200, headers: { 'Content-Type' => 'application/json' },
                         body: { status: 'success', atendimento: { protocolo: '2026121201', tipo_atendimento: 'SEM ACESSO A INTERNET' } }.to_json)

    post "#{url}/create_ticket", params: { service_id: 11_000, ticket_type_id: 109, description: 'Dúvida resolvida', closed: true, open_order: true,
                                           closing_description: 'Solução: orientado.', conversation_id: conversation.display_id },
                                 headers: agent.create_new_auth_token, as: :json

    expect(request).to have_been_requested
    expect(WebMock).not_to have_requested(:post, "#{base}/api/v1/integracao/atendimento").with(body: hash_including('abrir_os' => true))
    expect(conversation.messages.activity.last.content).to include('2026121201', 'already closed')
  end

  it "writes the record's summary in sections from the whole conversation with the Assistant's AI" do
    credential = create(:credential, account: account, provider: 'openai', api_key: 'sk-test-123456')
    account.ai_feature_settings.create!(feature: 'copilot', credential: credential, model: 'gpt-4.1-mini')
    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :incoming, content: 'Estou sem internet')
    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, sender: nil,
                     content: 'Reiniciei seu equipamento', content_attributes: { 'ai_agent' => { 'id' => 1, 'name' => 'Kaio' } })
    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, sender: agent,
                     content: 'Troquei o cabo de rede e voltou')
    written = "Relato do cliente: sem internet.\n=== FECHAMENTO ===\nSolução: cabo trocado."
    request = stub_request(:post, 'https://api.openai.com/v1/chat/completions')
              .with(body: a_string_including('Cliente: Estou sem internet', 'Agente de IA Kaio: Reiniciei seu equipamento',
                                             "Atendente #{agent.available_name}: Troquei o cabo de rede e voltou", 'Atendimento do atendente'))
              .to_return(status: 200, body: { choices: [{ message: { content: written } }] }.to_json,
                         headers: { 'Content-Type' => 'application/json' })

    post "#{url}/ticket_summary", params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    expect(request).to have_been_requested
    opening = "#{I18n.t('hubsoft.summary.protocol', protocol: ConversationTools::Protocol.for(conversation))}\nRelato do cliente: sem internet."
    expect(response.parsed_body).to eq('opening' => opening, 'closing' => 'Solução: cabo trocado.',
                                       'summary' => "#{opening}\nSolução: cabo trocado.")
  end

  it "rewrites an open ticket's description and closes it, marking the conversation's record closed" do
    conversation.update!(additional_attributes: { 'hubsoft_ticket' => { 'id' => 501, 'protocol' => '2026120901', 'open' => true } })
    request = stub_request(:put, "#{base}/api/v1/integracao/atendimento/501")
              .with(body: hash_including('descricao' => "Relato do cliente: sem internet.\nSolução: cabo trocado.", 'fechar_atendimento' => true))
              .to_return(status: 200, body: { status: 'success', msg: 'Atendimento atualizado com sucesso',
                                              atendimento: { id_atendimento: 501, protocolo: '2026120901' } }.to_json,
                         headers: { 'Content-Type' => 'application/json' })

    post "#{url}/update_ticket", params: { conversation_id: conversation.display_id, ticket_id: 501, close: true,
                                           description: "Relato do cliente: sem internet.\nSolução: cabo trocado." },
                                 headers: agent.create_new_auth_token, as: :json

    expect(request).to have_been_requested
    expect(response.parsed_body).to eq('message' => 'Atendimento atualizado com sucesso', 'protocol' => '2026120901')
    note = I18n.t('hubsoft.ticket.activity_updated_closed', agent: agent.available_name, protocol: '2026120901')
    expect(conversation.messages.activity.last.content).to eq(note)
    expect(conversation.reload.additional_attributes['hubsoft_ticket']['open']).to be(false)
  end

  it 'requires the conversation to open a ticket' do
    post "#{url}/create_ticket", params: { service_id: 11_000, description: 'Sem internet' }, headers: agent.create_new_auth_token, as: :json

    expect(response).not_to have_http_status(:ok)
  end

  it 'restarts the CPE of the service by its serial and records it in the conversation' do
    service_with_cpe = customer[:servicos].first.merge(phy_addr: '485754437D38A19E')
    stub_request(:get, "#{base}/api/v1/integracao/cliente")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000'))
      .to_return(status: 200, body: { clientes: [customer.merge(servicos: [service_with_cpe])] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    reboot = stub_request(:post, "#{base}/api/v1/integracao/rede/reiniciar_cpe/485754437D38A19E")
             .to_return(status: 200, body: { status: 'success', msg: 'Comando de reinicialização executado com sucesso!' }.to_json,
                        headers: { 'Content-Type' => 'application/json' })

    perform_enqueued_jobs do
      post "#{url}/reboot_cpe", params: { service_id: 11_000, conversation_id: conversation.display_id }, headers: agent.create_new_auth_token,
                                as: :json
    end

    expect(response).to have_http_status(:accepted)
    expect(response.parsed_body['message']).to eq(I18n.t('hubsoft.reboot_cpe.requested'))
    expect(reboot).to have_been_requested
    expect(conversation.messages.activity.last.content).to include('11000', 'Comando de reinicialização executado com sucesso!')
  end

  it 'records in the conversation when HubSoft takes too long to restart' do
    service_with_cpe = customer[:servicos].first.merge(phy_addr: '485754437D38A19E')
    stub_request(:get, "#{base}/api/v1/integracao/cliente")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000'))
      .to_return(status: 200, body: { clientes: [customer.merge(servicos: [service_with_cpe])] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    stub_request(:post, "#{base}/api/v1/integracao/rede/reiniciar_cpe/485754437D38A19E").to_timeout

    perform_enqueued_jobs do
      post "#{url}/reboot_cpe", params: { service_id: 11_000, conversation_id: conversation.display_id }, headers: agent.create_new_auth_token,
                                as: :json
    end

    expect(response).to have_http_status(:accepted)
    expect(conversation.messages.activity.last.content).to start_with('⚠️')
  end

  it 'reports the restart when HubSoft answers without JSON' do
    service_with_cpe = customer[:servicos].first.merge(phy_addr: '485754437D38A19E')
    stub_request(:get, "#{base}/api/v1/integracao/cliente")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000'))
      .to_return(status: 200, body: { clientes: [customer.merge(servicos: [service_with_cpe])] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    stub_request(:post, "#{base}/api/v1/integracao/rede/reiniciar_cpe/485754437D38A19E")
      .to_return(status: 200, body: 'Comando enviado', headers: { 'Content-Type' => 'application/json' })

    perform_enqueued_jobs do
      post "#{url}/reboot_cpe", params: { service_id: 11_000, conversation_id: conversation.display_id }, headers: agent.create_new_auth_token,
                                as: :json
    end

    expect(response).to have_http_status(:accepted)
    expect(conversation.messages.activity.last.content).to include(I18n.t('hubsoft.reboot_cpe.done'))
  end

  it 'does not restart a service without a CPE serial' do
    stub_request(:get, "#{base}/api/v1/integracao/cliente")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000'))
      .to_return(status: 200, body: { clientes: [customer] }.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{url}/reboot_cpe", params: { service_id: 11_000 }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq(I18n.t('hubsoft.errors.no_cpe'))
  end

  describe 'sending an invoice PDF' do
    let(:invoice_link) { 'https://api.kznet.hubsoft.com.br/pdf/fatura/abc' }

    before do
      stub_request(:get, "#{base}/api/v1/integracao/cliente/financeiro")
        .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000', apenas_pendente: 'sim'))
        .to_return(status: 200, body: { faturas: [{ id_fatura: 5, valor: 50, data_vencimento: '2026-12-11', link: invoice_link }] }.to_json,
                   headers: { 'Content-Type' => 'application/json' })
    end

    it 'attaches the PDF downloaded from HubSoft to a message for the customer' do
      stub_request(:get, invoice_link).to_return(status: 200, body: "%PDF-1.4\nfatura", headers: { 'Content-Type' => 'application/pdf' })

      post "#{url}/send_invoice_pdf", params: { service_id: 11_000, invoice_id: 5, conversation_id: conversation.display_id, caption: 'Sua fatura' },
                                      headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      message = conversation.messages.outgoing.last
      expect(message.content).to eq('Sua fatura')
      expect(message.attachments.first.file.filename.to_s).to eq('fatura-2026-12-11.pdf')
      expect(message.attachments.first.file.content_type).to eq('application/pdf')
    end

    it 'refuses a link that does not return a PDF' do
      stub_request(:get, invoice_link).to_return(status: 200, body: '<html>Fatura expirada</html>')

      post "#{url}/send_invoice_pdf", params: { service_id: 11_000, invoice_id: 5, conversation_id: conversation.display_id },
                                      headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(conversation.messages.outgoing).to be_empty
    end
  end
end
