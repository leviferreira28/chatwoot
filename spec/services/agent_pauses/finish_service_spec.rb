require 'rails_helper'

RSpec.describe AgentPauses::FinishService do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:account_user) { agent.account_users.find_by(account: account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:pause_reason) { create(:pause_reason, account: account) }
  let(:pause) { AgentPauses::StartService.new(account_user: account_user, pause_reason: pause_reason).perform }

  it 'ends the pause, records who ended it and puts the agent back online' do
    described_class.new(agent_pause: pause, ended_by: admin).perform

    expect(pause.reload.ended_at).to be_present
    expect(pause.ended_by).to eq(admin)
    expect(account_user.reload.availability).to eq('online')
  end

  it 'keeps the first ending when called twice' do
    described_class.new(agent_pause: pause, ended_by: agent).perform
    described_class.new(agent_pause: pause, ended_by: admin).perform

    expect(pause.reload.ended_by).to eq(agent)
  end
end
