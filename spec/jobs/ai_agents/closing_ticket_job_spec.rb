require 'rails_helper'

RSpec.describe AiAgents::ClosingTicketJob do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575992511474') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }
  let(:base) { 'https://api.kznet.hubsoft.com.br' }
  let(:json) { { 'Content-Type' => 'application/json' } }
  let(:agent) { Struct.new(:name).new('Katia') }
  let(:reason) { account.service_reasons.create!(name: 'segunda_via', description: 'Boleto', hubsoft_ticket_type_id: 109) }
  let(:state) { AgentConversationState.for_conversation(conversation) }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: base, client_id: '89', client_secret: 'secret', username: 'api@kznet', password: 'pass')
    stub_request(:post, "#{base}/oauth/token").to_return(status: 200, body: { access_token: 'tok', expires_in: 2_592_000 }.to_json, headers: json)
    stub_request(:get, "#{base}/api/v1/integracao/configuracao/tipo_atendimento")
      .to_return(status: 200, body: { tipos_atendimento: [{ id_tipo_atendimento: 109, descricao: 'SEGUNDA VIA' }] }.to_json, headers: json)
    stub_request(:get, "#{base}/api/v1/integracao/cliente/atendimento")
      .with(query: hash_including({}))
      .to_return(status: 200, body: { atendimentos: [] }.to_json, headers: json)
    stub_request(:get, "#{base}/api/v1/integracao/configuracao/status_atendimento")
      .to_return(status: 200, body: { status_atendimento: [{ id_atendimento_status: 24, prefixo: 'resolvido' }] }.to_json, headers: json)
  end

  def ticket(summary: 'encerramento: pediu a 2ª via, enviada', opening: nil, closing: nil)
    AiAgents::ClosingTicket.new(conversation: conversation, state: state, agent: agent, service_reason: reason, summary: summary,
                                opening: opening, closing: closing).payload
  end

  it 'registers the conversation the AI closed already closed in HubSoft, with its summary' do
    state.store!('clientes' => [{ 'cliente_id' => '8', 'contratos' => [{ 'contrato_id' => '11000' }] }], 'contrato_selecionado' => '11000')
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")
              .with(body: hash_including('id_cliente_servico' => '11000', 'id_tipo_atendimento' => 109, 'id_atendimento_status' => 24,
                                         'descricao' => a_string_including('Katia', 'pediu a 2ª via, enviada')))
              .to_return(status: 200, body: { atendimento: { protocolo: '2026122201', tipo_atendimento: 'SEGUNDA VIA' } }.to_json,
                         headers: json)

    described_class.perform_now(conversation.id, ticket)

    expect(request).to have_been_requested
    expect(conversation.messages.activity.last.content).to include('Katia', '2026122201')
  end

  it 'uses the opening and closing the agent wrote itself, with no other AI call' do
    state.store!('clientes' => [{ 'cliente_id' => '8', 'contratos' => [{ 'contrato_id' => '11000' }] }], 'contrato_selecionado' => '11000')
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")
              .with(body: hash_including('descricao' => a_string_including('Katia', ConversationTools::Protocol.for(conversation),
                                                                           'Pediu a 2ª via.'),
                                         'parametros_fechamento' => hash_including(
                                           'descricao_fechamento' => a_string_including('Fatura enviada; resolvido.')
                                         )))
              .to_return(status: 200, body: { atendimento: { protocolo: '2026122203', tipo_atendimento: 'SEGUNDA VIA' } }.to_json,
                         headers: json)

    described_class.perform_now(conversation.id, ticket(opening: 'Pediu a 2ª via.', closing: 'Fatura enviada; resolvido.'))

    expect(request).to have_been_requested
    expect(WebMock).not_to have_requested(:post, 'https://api.openai.com/v1/chat/completions')
  end

  it "splits the record into opening and closing with the Assistant's AI, as the close dialog does" do
    state.store!('clientes' => [{ 'cliente_id' => '8', 'contratos' => [{ 'contrato_id' => '11000' }] }], 'contrato_selecionado' => '11000')
    credential = create(:credential, account: account, provider: 'openai', api_key: 'sk-test-123456')
    account.ai_feature_settings.create!(feature: 'copilot', credential: credential, model: 'gpt-4.1-mini')
    written = "Relato do cliente: pediu a 2ª via.\n=== FECHAMENTO ===\nAtendimento da IA: enviou a fatura.\nSolução: resolvido."
    stub_request(:post, 'https://api.openai.com/v1/chat/completions')
      .to_return(status: 200, body: { choices: [{ message: { content: written } }] }.to_json, headers: json)
    request = stub_request(:post, "#{base}/api/v1/integracao/atendimento")
              .with(body: hash_including('descricao' => a_string_including('Katia', 'Relato do cliente: pediu a 2ª via.'),
                                         'parametros_fechamento' => hash_including(
                                           'descricao_fechamento' => a_string_including('Solução: resolvido.')
                                         )))
              .to_return(status: 200, body: { atendimento: { protocolo: '2026122202', tipo_atendimento: 'SEGUNDA VIA' } }.to_json,
                         headers: json)

    described_class.perform_now(conversation.id, ticket)

    expect(request).to have_been_requested
  end

  it 'notes in the conversation why it could not register without a contract' do
    described_class.perform_now(conversation.id, ticket)

    expect(WebMock).not_to have_requested(:post, "#{base}/api/v1/integracao/atendimento")
    expect(conversation.messages.activity.last.content).to eq(I18n.t('ai_agents.ticket.skipped.no_service'))
  end
end
