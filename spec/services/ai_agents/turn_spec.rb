require 'rails_helper'

RSpec.describe AiAgents::Turn do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: nil, status: :pending) }
  let(:main_key) { create(:credential, account: account, provider: 'openai', api_key: 'sk-main-123456') }
  let(:backup_key) { create(:credential, account: account, provider: 'deepseek', api_key: 'sk-backup-123456') }
  let(:katia) do
    account.ai_agents.create!(name: 'Katia', role: 'triagem', credential: main_key, model: 'gpt-test', tools: [],
                              fallbacks: [{ 'credential_id' => backup_key.id, 'model' => 'deepseek-chat' }])
  end
  let(:session) { AiAgents::Session.new(conversation) }
  # OpenAI agents answer through the Responses API (they reason before answering)
  let(:openai) { 'https://api.openai.com/v1/responses' }
  let(:deepseek) { 'https://api.deepseek.com/v1/chat/completions' }
  let(:json) { { 'Content-Type' => 'application/json' } }

  # What is saved now: the services write through their own copies
  def saved_session
    AiAgents::Session.new(conversation)
  end

  # The turn, then its balloons sent one by one (the pauses don't wait in tests)
  def run_turn
    perform_enqueued_jobs(only: AiAgents::DeliveryJob) { described_class.new(conversation: conversation).perform }
  end

  # The same answer in both shapes: Responses API (OpenAI) and chat completions (the fallback)
  def answer_with(fields)
    text = fields.to_json
    body = { output: [{ type: 'message', content: [{ type: 'output_text', text: text }] }], choices: [{ message: { content: text } }] }
    { status: 200, headers: json, body: body.to_json }
  end

  def customer_says(content)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: content)
  end

  def ai_replies
    conversation.messages.where(message_type: :outgoing, private: false).reorder(:id).pluck(:content)
  end

  before do
    stub_const('AiAgents::ModelCall::RETRY_PAUSE_SECONDS', 0)
    session.start!(katia)
    customer_says('oi, minha internet caiu')
  end

  it "answers in the agent's name and marks the message as answered" do
    request = stub_request(:post, openai).to_return(answer_with(acao: 'responder', resposta: 'Oi! Vou te ajudar.', motivo: 'saudacao: oi'))

    run_turn

    expect(ai_replies).to eq(["Oi!\nVou te ajudar."])
    expect(request.with { |req| req.body.include?('# Mensagem do cliente\\noi, minha internet caiu') }).to have_been_made
    expect(saved_session.last_answered_id).to eq(conversation.messages.incoming.last.id)
    run_turn
    expect(request).to have_been_made.once
  end

  it 'tries the fallback when the main model fails' do
    stub_request(:post, openai).to_return(status: 500, headers: json, body: { error: { message: 'down' } }.to_json)
    stub_request(:post, deepseek).to_return(answer_with(acao: 'responder', resposta: 'Respondi pela reserva.'))

    run_turn

    expect(ai_replies).to eq(['Respondi pela reserva.'])
  end

  it 'tries the main model again after a passing failure, before the fallback' do
    stub_request(:post, openai).to_return({ status: 503, headers: json, body: { error: { message: 'busy' } }.to_json },
                                          answer_with(acao: 'responder', resposta: 'Respondi no segundo pedido.'))
    backup = stub_request(:post, deepseek)

    run_turn

    expect(ai_replies).to eq(['Respondi no segundo pedido.'])
    expect(backup).not_to have_been_made
  end

  it 'hands over to people when every model fails' do
    stub_request(:post, openai).to_return(status: 500, headers: json, body: '{}')
    stub_request(:post, deepseek).to_return(status: 500, headers: json, body: '{}')

    run_turn

    expect(ai_replies).to eq([I18n.t('ai_agents.engine.hand_over_reply')])
    expect(saved_session.active).to be(false)
    expect(conversation.reload.status).to eq('open')
  end

  it 'escalates to the team of the reason of service, with a note and its label' do
    team = create(:team, account: account)
    account.service_reasons.create!(name: 'sem_conexao', description: 'Sem internet', team: team, label_title: 'sem_conexao')
    stub_request(:post, openai).to_return(answer_with(acao: 'escalar', resposta: 'Já te passo para a equipe.',
                                                      motivo: 'escalacao: sem sinal após reinício', motivo_atendimento: 'sem_conexao'))

    run_turn

    conversation.reload
    expect(conversation).to have_attributes(team: team, status: 'open')
    expect(conversation.label_list).to include('sem_conexao')
    expect(conversation.messages.where(private: true).last.content).to include('Katia', 'sem_conexao', 'sem sinal após reinício')
    expect(saved_session.active).to be(false)
    # Reports: the AI's reply carries its agent (what counts it as a bot reply), and the team's waiting starts at the handover
    expect(conversation.messages.outgoing.where(private: false).last.content_attributes['ai_agent']).to include('name' => 'Katia')
    expect(conversation.waiting_since).to be_within(1.minute).of(Time.current)
  end

  it "gives the conversation the reason's priority, urgent after a critical diagnosis, and never lowers it" do
    account.service_reasons.create!(name: 'sem_conexao', description: 'Sem internet', priority: 'high')
    stub_request(:post, openai).to_return(answer_with(acao: 'escalar', resposta: 'Já te passo para a equipe.',
                                                      motivo: 'escalacao: sem sinal', motivo_atendimento: 'sem_conexao'))

    run_turn
    expect(conversation.reload.priority).to eq('high')

    state = AgentConversationState.for_conversation(conversation)
    state.store!('contrato_selecionado' => '12', 'diagnostico' => { 'contrato_id' => '12', 'severity' => 'critica' })
    expect(AiAgents::EscalationPriority.new(state: state, service_reason: ServiceReason.last).value).to eq('urgent')
    expect(AiAgents::DeliveryJob.raised_priority('urgent', 'low')).to eq('urgent')
  end

  it 'hands over to the team when the escalar tool was called, even if the reply came with another action' do
    arguments = { resumo: 'planos sem dados', relato: 'quer o plano de 600', feito: 'base consultada', sugestao: 'passar os valores' }
    tool_call = { output: [{ type: 'function_call', call_id: 'c1', name: 'escalar', arguments: arguments.to_json }] }
    stub_request(:post, openai).to_return({ status: 200, headers: json, body: tool_call.to_json },
                                          answer_with(acao: 'responder', resposta: 'Vou confirmar com nossa equipe especializada.'))

    run_turn

    expect(saved_session.active).to be(false)
    labels = %w[relato feito sugestao].index_with { |field| I18n.t("ai_agents.engine.escalation_fields.#{field}") }
    expect(conversation.messages.where(private: true).last.content)
      .to include('planos sem dados', "#{labels['relato']}: quer o plano de 600", "#{labels['feito']}: base consultada",
                  "#{labels['sugestao']}: passar os valores")
    expect(conversation.reload.additional_attributes['ai_handoff']['summary']).to include('planos sem dados')
  end

  it "sends the team's out-of-office message when it escalates to a closed team" do
    team = create(:team, account: account, business_hours_enabled: true, business_hours: [], out_of_office_message: 'Voltamos às 8h.')
    account.service_reasons.create!(name: 'sem_conexao', description: 'Sem internet', team: team)
    stub_request(:post, openai).to_return(answer_with(acao: 'escalar', resposta: 'Já te passo para a equipe.',
                                                      motivo_atendimento: 'sem_conexao'))

    run_turn

    expect(conversation.messages.template.last&.content).to eq('Voltamos às 8h.')
  end

  it 'lets the new agent answer the same message after a transfer' do
    kaio = account.ai_agents.create!(name: 'Kaio', role: 'suporte', credential: main_key, model: 'gpt-kaio', tools: [])
    stub_request(:post, openai).with { |req| req.body.include?('"gpt-test"') }
                               .to_return(answer_with(acao: 'transferir', novo_agente: 'suporte', resposta: '',
                                                      motivo: 'transferencia: sem internet', motivo_atendimento: 'sem_conexao'))
    stub_request(:post, openai).with { |req| req.body.include?('"gpt-kaio"') }
                               .to_return(answer_with(acao: 'aguardar', resposta: 'Sou o Kaio. Qual o seu CPF?'))

    run_turn

    expect(ai_replies).to eq(['Sou o Kaio.', 'Qual o seu CPF?'])
    expect(saved_session.agent).to eq(kaio)
    expect(conversation.messages.activity.last.content).to include('Katia', 'Kaio')
  end

  it 'gives the handoff only to the first answer of the agent that received it' do
    account.ai_agents.create!(name: 'Kaio', role: 'suporte', credential: main_key, model: 'gpt-kaio', tools: [])
    stub_request(:post, openai).with { |req| req.body.include?('"gpt-test"') }
                               .to_return(answer_with(acao: 'transferir', novo_agente: 'suporte', resposta: '',
                                                      motivo: 'transferencia: sem internet', motivo_atendimento: 'sem_conexao'))
    kaio_turns = stub_request(:post, openai).with { |req| req.body.include?('"gpt-kaio"') }
                                            .to_return(answer_with(acao: 'aguardar', resposta: 'Qual o seu CPF?'))

    run_turn
    customer_says('123')
    run_turn

    expect(kaio_turns.with { |req| req.body.include?('\\"reentrada\\":1') }).to have_been_made.once
    expect(saved_session.handoff).to eq({})
  end

  it 'sends nothing when a person answered while the AI was thinking' do
    stub_request(:post, openai).to_return(lambda do |_request|
      AiAgents::Session.new(conversation).stop!
      answer_with(acao: 'responder', resposta: 'Resposta atrasada')
    end)

    run_turn

    expect(ai_replies).to be_empty
    expect(saved_session.active).to be(false)
  end

  it 'keeps what the tools saved during the turn' do
    stub_request(:post, openai).to_return(lambda do |_request|
      AgentConversationState.for_conversation(conversation).store!('clientes' => [{ 'cliente_id' => '7' }])
      answer_with(acao: 'responder', resposta: 'Achei o seu cadastro.')
    end)

    run_turn

    expect(AgentConversationState.for_conversation(conversation).customers).to eq([{ 'cliente_id' => '7' }])
    expect(saved_session.last_answered_id).to be_positive
  end

  it 'keeps the conversation when the AI transfers to an agent that does not exist' do
    stub_request(:post, openai).to_return(answer_with(acao: 'transferir', novo_agente: 'financeiro', resposta: 'Vou verificar.'))

    run_turn

    expect(ai_replies).to eq(['Vou verificar.'])
    expect(saved_session.agent).to eq(katia)
    expect(conversation.reload.status).to eq('pending')
  end

  it 'hands over with the instability message when the reply has too many balloons' do
    long = Array.new(8) { |index| "Pergunta número #{index}?" }.join("\n\n")
    stub_request(:post, openai).to_return(answer_with(acao: 'responder', resposta: long))

    run_turn

    expect(ai_replies).to eq([AiAgents::Delivery::INSTABILITY_REPLY])
    expect(saved_session.active).to be(false)
    expect(conversation.reload.status).to eq('open')
  end

  it 'applies a message filter without calling the AI' do
    AiAgentFilter.create_defaults(account)
    conversation.messages.incoming.destroy_all
    customer_says('ok')

    run_turn

    expect(conversation.reload.status).to eq('resolved')
    expect(a_request(:post, openai)).not_to have_been_made
  end
end
