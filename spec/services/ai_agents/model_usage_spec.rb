require 'rails_helper'

RSpec.describe AiAgents::ModelUsage do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:refusal) { "gpt-6-luna: 400: Response input messages must contain the word 'json'" }

  def log(kind, details)
    ConversationAiLog.create!(account: account, conversation: conversation, kind: kind, title: 'responder', details: details)
  end

  before do
    log('step', { 'agente' => 'Júlia', 'modelo' => 'gpt-6-luna' })
    log('step', { 'agente' => 'Júlia', 'modelo' => 'gpt-6-luna', 'falhas' => ['gpt-6-luna: 429: Rate limit'] })
    log('step', { 'agente' => 'Júlia', 'modelo' => 'deepseek-flash', 'falhas' => [refusal, refusal] })
    log('error', { 'agente' => 'Kaio', 'erro' => "#{refusal} | deepseek-flash: 500: down" })
  end

  it 'counts the answers by a reserve model and the failed ones, not a retry on the same model' do
    usage = described_class.new(account: account, period: 'today').perform

    expect(usage[:agents]).to contain_exactly({ name: 'Júlia', total: 3, reserve: 1, failed: 0 },
                                              { name: 'Kaio', total: 1, reserve: 0, failed: 1 })
    expect(usage[:items].pluck(:kind)).to eq(%w[failed reserve])
    expect(usage[:items].last).to include(model: 'deepseek-flash', conversation_id: conversation.display_id)
  end

  it 'groups the same error of the same model' do
    groups = described_class.new(account: account, period: '7').perform[:groups]

    expect(groups.first).to include(model: 'gpt-6-luna', count: 3, error: start_with('400: Response input'))
    expect(groups.pluck(:model)).to contain_exactly('gpt-6-luna', 'deepseek-flash')
  end

  it 'reads one agent and leaves the logs before the period out' do
    usage = travel_to(2.days.from_now) do
      log('step', { 'agente' => 'Kaio', 'modelo' => 'gpt-6-luna' })
      described_class.new(account: account, period: 'today', agent_name: 'Kaio').perform
    end

    expect(usage[:agents]).to eq([{ name: 'Kaio', total: 1, reserve: 0, failed: 0 }])
    expect(usage[:items]).to be_empty
  end
end
