require 'rails_helper'

RSpec.describe AiAgentFollowup do
  let(:account) { create(:account) }
  let(:agent) { account.ai_agents.create!(name: 'Katia', role: 'triagem', tools: []) }

  it 'starts off, with the n8n times' do
    expect(agent.followup_settings).to eq(AiAgentFollowup::FOLLOWUP_DEFAULTS)
    expect(agent).not_to be_followup_on
  end

  it 'keeps the times as numbers and the switch as true or false' do
    agent.update!(followup: { 'ativo' => 'true', 'primeira_min' => '45', 'inicio' => '7', 'fim' => '20' })

    expect(agent.reload.followup_settings).to include('ativo' => true, 'primeira_min' => 45, 'inicio' => 7, 'fim' => 20)
  end

  it 'refuses times out of range and hours that end before they start' do
    expect(agent.update(followup: { 'primeira_min' => 1 })).to be(false)
    expect(agent.update(followup: { 'inicio' => 19, 'fim' => 8 })).to be(false)
  end
end
