require 'rails_helper'

RSpec.describe AiAgents::Outbox do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:agent) { account.ai_agents.create!(name: 'Katia', role: 'triagem') }

  it 'splits a long answer into balloons of up to 350 characters, at most 6' do
    paragraphs = Array.new(10) { |index| "Parágrafo #{index} #{'x' * 250}" }

    balloons = described_class.balloons(paragraphs.join("\n\n"))

    expect(balloons.size).to eq(6)
    expect(balloons.first(5)).to all(satisfy { |balloon| balloon.length <= 350 })
    expect(balloons.join).to include('Parágrafo 9')
  end

  it 'joins short paragraphs in one balloon' do
    expect(described_class.balloons("Oi, Maria!\n\nComo posso ajudar?")).to eq(["Oi, Maria!\n\nComo posso ajudar?"])
  end

  it "sends the reply and notes with the agent's name" do
    outbox = described_class.new(conversation: conversation, agent: agent)

    outbox.reply('Olá!')
    outbox.note('Resumo para a equipe')

    reply, note = conversation.messages.reorder(:id).last(2)
    expect(reply).to have_attributes(content: 'Olá!', message_type: 'outgoing', private: false, sender: nil)
    expect(reply.content_attributes['ai_agent']).to eq('id' => agent.id, 'name' => 'Katia')
    expect(note).to have_attributes(private: true, content: 'Resumo para a equipe')
  end
end
