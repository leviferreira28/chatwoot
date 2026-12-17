require 'rails_helper'

RSpec.describe 'Agent limit of the account plan', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }

  before do
    admin
    account.update!(kz_plan: KzPlan.create!(name: 'Solo', agents_limit: 1))
  end

  it 'refuses a new agent over the plan and does not count a Super Admin in support access' do
    create(:account_user, account: account, user: create(:super_admin), role: :administrator,
                          accepts_conversations: false, accepts_calls: false, support_expires_at: 1.hour.from_now)

    post "/api/v1/accounts/#{account.id}/agents", params: { name: 'Novo', email: 'novo@kznet.com.br', role: 'agent' },
                                                     headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:payment_required)
    expect(response.parsed_body['error']).to eq(I18n.t('kz_plans.errors.agents_limit'))
    expect(account.plan_agents_count).to eq(1)
  end
end
