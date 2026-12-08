require 'rails_helper'

RSpec.describe AgentPause do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:pause_reason) { create(:pause_reason, account: account, max_duration_minutes: 10) }
  let(:agent_pause) { create(:agent_pause, account: account, user: agent, pause_reason: pause_reason, started_at: 15.minutes.ago) }

  it 'allows only one open pause per agent' do
    agent_pause

    second_pause = build(:agent_pause, account: account, user: agent, pause_reason: pause_reason)

    expect(second_pause).not_to be_valid
  end

  it 'can be ended once and is immutable afterwards' do
    expect(agent_pause.update(ended_at: Time.current, ended_by: agent)).to be(true)
    expect(agent_pause.update(ended_at: 1.minute.from_now)).to be(false)
  end

  it 'does not allow editing the reason of an open pause' do
    expect(agent_pause.update(reason_name: 'Other')).to be(false)
  end

  it 'cannot be deleted' do
    expect(agent_pause.destroy).to be(false)
    expect(described_class.exists?(agent_pause.id)).to be(true)
  end

  it 'reports duration and whether the time limit was exceeded' do
    freeze_time do
      expect(agent_pause.duration_seconds).to eq(15.minutes.to_i)
      expect(agent_pause.exceeded?).to be(true)
    end
  end
end
