require 'rails_helper'

RSpec.describe AiAgents::FollowupScanJob do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:agent) { account.ai_agents.create!(name: 'Katia', role: 'triagem', tools: [], followup: { 'ativo' => true }) }

  before { AiAgentInbox.create!(account: account, inbox: inbox, ai_agent: agent) }

  def conversation_last_active(time, assignee: nil)
    conversation = create(:conversation, account: account, inbox: inbox, assignee: assignee, status: :pending)
    conversation.update!(last_activity_at: time)
    conversation
  end

  it 'checks the stopped conversations of the AI channels, not the recent nor the assigned ones' do
    stopped = conversation_last_active(40.minutes.ago)
    conversation_last_active(1.minute.ago)
    conversation_last_active(40.minutes.ago, assignee: create(:user, account: account))

    expect { described_class.perform_now }.to have_enqueued_job(AiAgents::FollowupJob).with(stopped.id).exactly(:once)
  end

  it 'does nothing when no agent picks conversations up' do
    agent.update!(followup: { 'ativo' => false })
    conversation_last_active(40.minutes.ago)

    expect { described_class.perform_now }.not_to have_enqueued_job(AiAgents::FollowupJob)
  end
end
