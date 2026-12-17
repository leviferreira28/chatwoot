require 'rails_helper'

RSpec.describe AccountKzPlan do
  let(:account) { create(:account) }

  it 'blocks a new channel over the limit of its kind or the total' do
    account.update!(kz_plan: KzPlan.create!(name: 'Um site', inbox_limits: { 'web_widget' => 1, 'total' => 2 }))
    create(:inbox, account: account)

    expect { create(:inbox, account: account) }.to raise_error(CustomExceptions::Inbox::PlanLimitExceeded)
    create(:inbox, account: account, channel: build(:channel_api, account: account))
    expect { create(:inbox, account: account, channel: build(:channel_api, account: account)) }
      .to raise_error(CustomExceptions::Inbox::PlanLimitExceeded)
  end

  it 'has no limits without a plan' do
    expect(account.inbox_limit_reached?('Channel::WebWidget')).to be(false)
    expect(account.usage_limits[:agents]).to eq(ChatwootApp.max_limit)
  end
end
