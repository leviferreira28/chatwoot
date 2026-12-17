require 'rails_helper'

RSpec.describe 'Support access in the account', type: :request do
  let(:account) { create(:account) }
  let(:super_admin) { create(:super_admin) }
  let!(:support) do
    create(:account_user, account: account, user: super_admin, role: :administrator, accepts_conversations: false,
                          accepts_calls: false, support_expires_at: 1.hour.from_now)
  end
  let(:agent) { create(:user, account: account, role: :agent) }

  it 'leaves the support agent out of the agent list' do
    get "/api/v1/accounts/#{account.id}/agents", headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body.pluck('id')).to contain_exactly(agent.id)
  end

  it 'lets the Super Admin leave the account' do
    delete "/api/v1/accounts/#{account.id}/support_access", headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(AccountUser.exists?(support.id)).to be(false)
  end

  it 'ends the access on the next request once the hour is over' do
    travel 61.minutes do
      get "/api/v1/accounts/#{account.id}/agents", headers: super_admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(AccountUser.exists?(support.id)).to be(false)
    end
  end

  it 'removes expired accesses in the scheduled job and keeps the current ones' do
    expired = create(:account_user, account: create(:account), user: super_admin, role: :administrator,
                                    accepts_conversations: false, accepts_calls: false, support_expires_at: 1.minute.ago)

    SupportAccess::ExpireJob.perform_now

    expect(AccountUser.exists?(expired.id)).to be(false)
    expect(AccountUser.exists?(support.id)).to be(true)
  end
end
