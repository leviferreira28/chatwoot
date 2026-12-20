require 'rails_helper'

RSpec.describe AiAgents::DeliveryJob do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account, assignee: nil, status: :pending) }
  let(:parts) do
    [{ 'text' => 'Oi!', 'agent_id' => 1, 'agent_name' => 'Katia' }, { 'text' => 'Qual o seu CPF?', 'agent_id' => 1, 'agent_name' => 'Katia' }]
  end

  it 'sends one balloon and schedules the next after a typing pause' do
    expect { described_class.perform_now(conversation.id, parts, 0, nil) }
      .to have_enqueued_job(described_class).with(conversation.id, parts, 1, nil)
    expect(conversation.messages.outgoing.last).to have_attributes(content: 'Oi!', sender: nil)
    expect(conversation.messages.outgoing.last.content_attributes['ai_agent']).to eq('id' => 1, 'name' => 'Katia')
  end

  it 'keeps the pause between 1.2 and 6 seconds' do
    expect(described_class.pause('Oi')).to be >= 1.2
    expect(described_class.pause('x' * 1000)).to be <= 6.0
  end

  it 'hands the conversation to the team after the last balloon' do
    team = create(:team, account: account)

    described_class.perform_now(conversation.id, parts, 1, { 'action' => 'hand_to_team', 'team_id' => team.id, 'label' => 'segunda_via' })

    expect(conversation.reload).to have_attributes(team: team, status: 'open')
    expect(conversation.label_list).to include('segunda_via')
  end

  it 'stops sending when a person took the conversation, keeping the hand-over label and team' do
    conversation.update!(assignee: create(:user, account: account))
    team = create(:team, account: account)
    after = { 'action' => 'hand_to_team', 'team_id' => team.id, 'label' => 'segunda_via' }

    expect { described_class.perform_now(conversation.id, parts, 0, after) }.not_to change(conversation.messages.outgoing, :count)
    expect(conversation.reload).to have_attributes(team: team, status: 'open')
    expect(conversation.label_list).to include('segunda_via')
  end
end
