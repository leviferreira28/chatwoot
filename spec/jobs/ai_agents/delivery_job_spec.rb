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

  it 'shows "digitando..." before the next balloon, then sends it after the pause' do
    typing = instance_double(AiAgents::Typing, show: nil)
    allow(AiAgents::Typing).to receive(:new).with(conversation: conversation).and_return(typing)

    expect { described_class.perform_now(conversation.id, parts, 1, nil) }
      .to have_enqueued_job(described_class).with(conversation.id, parts, 1, nil, typed: true)
    expect(typing).to have_received(:show)
    expect(conversation.messages.outgoing.count).to eq(0)
  end

  it "pauses about the account's interval between balloons, 1 s by default" do
    expect(described_class.pause_ms(account)).to eq(1000)
    expect(described_class.pause(1000)).to be_between(0.8, 1.2)

    AgentToolSetting.for(account).update!(config: { 'pausa_baloes_ms' => 500 })
    expect(described_class.pause_ms(account)).to eq(500)
  end

  it 'hands the conversation to the team after the last balloon' do
    team = create(:team, account: account)

    after = { 'action' => 'hand_to_team', 'team_id' => team.id, 'label' => 'segunda_via' }
    described_class.perform_now(conversation.id, parts, 1, after, typed: true)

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
