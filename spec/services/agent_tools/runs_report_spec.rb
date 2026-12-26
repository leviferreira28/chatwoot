require 'rails_helper'

RSpec.describe AgentTools::RunsReport do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:other) { create(:conversation, account: account) }

  def run(tool, status, message, on: conversation)
    AgentToolRun.create!(account: account, conversation: on, tool: tool, status: status, agent: 'Júlia', message: message)
  end

  before do
    run('cadastro_prospect', 'refused', 'O HubSoft recusou o cadastro: data_nascimento: não é uma data válida')
    run('cadastro_prospect', 'refused', 'O HubSoft recusou o cadastro: data_nascimento: não é uma data válida', on: other)
    run('obter_cliente_telefone', 'success', 'ok')
  end

  it 'counts each tool calls and failures and groups the same failure' do
    report = described_class.new(account: account, period: '7').perform

    expect(report[:meta]).to include(count: 3, page: 1)
    expect(report[:summary]).to eq([{ tool: 'cadastro_prospect', total: 2, failures: 2 },
                                    { tool: 'obter_cliente_telefone', total: 1, failures: 0 }])
    expect(report[:groups].first).to include(tool: 'cadastro_prospect', status: 'refused', count: 2)
  end

  it 'finds the calls of one attendance by its number or its protocol, and filters by status' do
    protocol = ConversationTools::Protocol.for(conversation)

    by_number = described_class.new(account: account, period: 'today', search: "##{conversation.display_id}").perform
    by_protocol = described_class.new(account: account, period: 'today', search: protocol, status: 'refused').perform

    expect(by_number[:payload].map(&:conversation_id).uniq).to eq([conversation.id])
    expect(by_number[:meta][:count]).to eq(2)
    expect(by_protocol[:payload].map(&:tool)).to eq(['cadastro_prospect'])
  end

  it 'reads only the tools asked' do
    report = described_class.new(account: account, period: '30', tools: ['obter_cliente_telefone']).perform

    expect(report[:payload].map(&:tool)).to eq(['obter_cliente_telefone'])
  end
end
