require 'rails_helper'

RSpec.describe AiAgents::Outbox do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:agent) { account.ai_agents.create!(name: 'Katia', role: 'triagem') }

  it "posts a message and a note with the agent's name" do
    outbox = described_class.new(conversation: conversation, agent: agent)

    outbox.post('Olá!')
    outbox.note('Resumo para a equipe')

    reply, note = conversation.messages.reorder(:id).last(2)
    expect(reply).to have_attributes(content: 'Olá!', message_type: 'outgoing', private: false, sender: nil)
    expect(reply.content_attributes['ai_agent']).to eq('id' => agent.id, 'name' => 'Katia')
    expect(note).to have_attributes(private: true, content: 'Resumo para a equipe')
  end
end
