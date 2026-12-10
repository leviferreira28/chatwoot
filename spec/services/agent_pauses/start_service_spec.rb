require 'rails_helper'

RSpec.describe AgentPauses::StartService do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:account_user) { agent.account_users.find_by(account: account) }
  let(:pause_reason) { create(:pause_reason, account: account, name: 'Almoço', max_duration_minutes: 60) }

  it 'opens a pause with a snapshot of the reason and marks the agent busy' do
    pause = described_class.new(account_user: account_user, pause_reason: pause_reason).perform

    expect(pause).to have_attributes(user_id: agent.id, reason_name: 'Almoço', max_duration_minutes: 60, ended_at: nil)
    expect(account_user.reload.availability).to eq('busy')
  end

  it 'refuses a second pause while one is open' do
    described_class.new(account_user: account_user, pause_reason: pause_reason).perform

    expect { described_class.new(account_user: account_user, pause_reason: pause_reason).perform }
      .to raise_error(ActiveRecord::RecordInvalid)
  end

  it 'keeps the agent online when the pause covers only some teams' do
    team = create(:team, account: account)
    account_user.update!(availability: :online)

    pause = described_class.new(account_user: account_user, pause_reason: pause_reason, team_ids: [team.id]).perform

    expect(pause.team_ids).to eq([team.id])
    expect(account_user.reload.availability).to eq('online')
  end
end
