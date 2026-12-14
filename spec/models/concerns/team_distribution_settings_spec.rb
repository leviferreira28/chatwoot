require 'rails_helper'

RSpec.describe TeamDistributionSettings do
  let(:account) { create(:account) }

  it 'reads the team rules' do
    team = create(:team, account: account, distribution_config: {
                    'distribution_mode' => 'least_busy', 'max_assignment_limit' => 3, 'response_timeout_minutes' => '5',
                    'consecutive_assignment_limit' => 2, 'accept_timeout_on_transfer' => true
                  })

    expect(team.distribution_mode).to eq('least_busy')
    expect(team.max_assignment_limit).to eq(3)
    expect(team.response_timeout_minutes).to eq(5)
    expect(team.consecutive_assignment_limit).to eq(2)
    expect(team.accept_timeout_on_transfer?).to be(true)
  end

  it 'falls back to round robin and no limits' do
    team = create(:team, account: account)

    expect(team.distribution_mode).to eq('round_robin')
    expect(team.max_assignment_limit).to be_nil
  end

  it 'rejects invalid values' do
    team = build(:team, account: account, distribution_config: { 'max_assignment_limit' => 0, 'distribution_mode' => 'random' })

    expect(team).not_to be_valid
    expect(team.errors[:distribution_config]).to include('max_assignment_limit must be greater than 0', 'distribution_mode is invalid')
  end
end
