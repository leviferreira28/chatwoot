require 'rails_helper'

RSpec.describe AiAgents::Followup do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: nil, status: :pending) }
  let(:key) { create(:credential, account: account, provider: 'deepseek', api_key: 'sk-backup-123456') }
  let(:followup) { { 'ativo' => true, 'primeira_min' => 30, 'segunda_min' => 30, 'encerrar_min' => 20, 'inicio' => 0, 'fim' => 24 } }
  let(:katia) { account.ai_agents.create!(name: 'Katia', role: 'triagem', credential: key, model: 'deepseek-chat', tools: [], followup: followup) }
  let(:deepseek) { 'https://api.deepseek.com/v1/chat/completions' }

  def pick_up_text(text)
    stub_request(:post, deepseek).to_return(status: 200, headers: { 'Content-Type' => 'application/json' },
                                            body: { choices: [{ message: { content: text } }] }.to_json)
  end

  def run_followup
    perform_enqueued_jobs(only: AiAgents::DeliveryJob) { described_class.new(conversation: conversation, agent: katia).perform }
  end

  def ai_says(content)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :outgoing, content: content,
                     content_attributes: { 'ai_agent' => { 'id' => katia.id, 'name' => 'Katia' } })
  end

  def customer_says(content)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: content)
  end

  def ai_replies
    conversation.messages.where(message_type: :outgoing, private: false).reorder(:id).pluck(:content)
  end

  before do
    AiAgents::Session.new(conversation).start!(katia)
    customer_says('quero a segunda via')
    ai_says('Qual é o seu CPF?')
    pick_up_text('Oi! Ainda precisa da segunda via? Me passa o seu CPF 😊')
  end

  it 'picks the conversation up after the first wait, not before' do
    travel 20.minutes
    run_followup
    expect(ai_replies.size).to eq(1)

    travel 11.minutes
    run_followup
    expect(ai_replies.size).to be > 1
    expect(ai_replies.drop(1).join("\n")).to include('segunda via')
  end

  it 'picks it up twice and then closes it with the protocol, without a ticket when there was no demand' do
    travel 31.minutes
    run_followup
    travel 31.minutes
    run_followup
    pick_up_text('Como não tivemos retorno, vou encerrar por aqui. Quando precisar, é só chamar!')
    travel 21.minutes
    run_followup

    footer = I18n.t('ai_agents.followup.closing_footer', protocol: ConversationTools::Protocol.for(conversation))
    expect(ai_replies.join("\n").squish).to include(footer.squish)
    expect(conversation.reload).to be_resolved
    expect(conversation.ai_logs.last.title).to eq(I18n.t('ai_agents.followup.closed'))
    resolved_by = I18n.t('conversations.activity.status.resolved', user_name: I18n.t('ai_agents.activity_actor', agent: 'Katia'))
    expect(Conversations::ActivityMessageJob).to have_been_enqueued.with(conversation, hash_including(content: resolved_by))
  end

  it 'starts over when the customer answers' do
    travel 31.minutes
    run_followup
    customer_says('123.456.789-00')
    ai_says('Obrigada! Encontrei duas faturas.')
    travel 10.minutes
    replies = ai_replies.size
    run_followup

    expect(ai_replies.size).to eq(replies)
    travel 21.minutes
    run_followup
    expect(ai_replies.size).to be > replies
  end

  it 'leaves the conversation alone once a person takes it' do
    conversation.update!(assignee: create(:user, account: account, role: :agent))
    travel 31.minutes
    run_followup

    expect(ai_replies.size).to eq(1)
  end

  it 'waits for its hours' do
    allow(katia).to receive(:followup_hours?).and_return(false)
    travel 31.minutes
    run_followup

    expect(ai_replies.size).to eq(1)
  end
end
