require 'rails_helper'

RSpec.describe 'Super Admin plans', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:account) { create(:account) }

  before { sign_in(super_admin, scope: :super_admin) }

  it 'creates a plan with its price, limits and features' do
    post '/super_admin/kz_plans', params: {
      kz_plan: { name: 'Provedor 5', price: '199,90', trial_days: 7, agents_limit: 5, visible: '1',
                 inbox_limits: { total: 3, whatsapp_qr: 1, email: '' }, features: ['', 'campaigns', 'macros'] }
    }

    expect(response).to redirect_to('/super_admin/kz_plans')
    expect(KzPlan.last).to have_attributes(price_cents: 19_990, agents_limit: 5, visible: true,
                                           inbox_limits: { 'total' => 3, 'whatsapp_qr' => 1 }, features: %w[campaigns macros])
    get '/super_admin/kz_plans'
    expect(response.body).to include('Provedor 5')
  end

  it 'refuses a feature the plans cannot include' do
    post '/super_admin/kz_plans', params: { kz_plan: { name: 'X', features: ['not_a_feature'] } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(KzPlan.count).to eq(0)
  end

  it 'puts an account on a plan, switching its features, and keeps a plan in use from being deleted' do
    plan = KzPlan.create!(name: 'Básico', features: ['macros'])
    account.enable_features!('campaigns')

    post "/super_admin/accounts/#{account.id}/apply_plan", params: { kz_plan_id: plan.id }

    account.reload
    expect(account.kz_plan).to eq(plan)
    expect(account.feature_enabled?('macros')).to be(true)
    expect(account.feature_enabled?('campaigns')).to be(false)

    delete "/super_admin/kz_plans/#{plan.id}"
    expect(KzPlan.exists?(plan.id)).to be(true)
  end
end
