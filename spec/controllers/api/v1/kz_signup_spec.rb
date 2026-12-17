require 'rails_helper'

RSpec.describe 'KzChat public sign-up with a plan', type: :request do
  let!(:plan) { KzPlan.create!(name: 'Provedor', visible: true, trial_days: 7, agents_limit: 3, features: ['macros']) }
  let(:params) do
    { account_name: 'Nova Telecom', user_full_name: 'Maria Silva', email: 'maria@novatelecom.com.br', password: 'Password1!',
      document: '11.222.333/0001-81', phone: '(75) 99137-5419', kz_plan_id: plan.id }
  end

  it 'creates the account on the plan with its free trial, CPF/CNPJ and mobile' do
    with_modified_env ENABLE_ACCOUNT_SIGNUP: 'true' do
      post api_v1_accounts_url, params: params, as: :json
    end

    expect(response).to have_http_status(:success)
    account = Account.find_by!(name: 'Nova Telecom')
    expect(account.kz_plan).to eq(plan)
    expect(account.trial_ends_at).to be_within(1.minute).of(7.days.from_now)
    expect(account.custom_attributes).to include('document' => '11222333000181', 'phone' => '75991375419')
    expect(account.feature_enabled?('macros')).to be(true)
  end

  it 'refuses an invalid CPF/CNPJ, a missing mobile or a plan that is not listed' do
    with_modified_env ENABLE_ACCOUNT_SIGNUP: 'true' do
      post api_v1_accounts_url, params: params.merge(document: '123.456.789-00'), as: :json
      expect(response.parsed_body['error']).to eq(I18n.t('kz_signup.errors.document'))

      post api_v1_accounts_url, params: params.merge(phone: ''), as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      hidden = KzPlan.create!(name: 'Interno')
      post api_v1_accounts_url, params: params.merge(kz_plan_id: hidden.id), as: :json
      expect(response.parsed_body['error']).to eq(I18n.t('kz_signup.errors.plan'))
    end

    expect(Account.where(name: 'Nova Telecom')).to be_empty
  end

  it 'lists only the plans on the pricing page' do
    KzPlan.create!(name: 'Interno')

    get '/api/v1/kz_plans'

    expect(response.parsed_body['plans'].pluck('name')).to eq(['Provedor'])
  end

  it 'suspends the account when the free trial is over' do
    account = create(:account, trial_ends_at: 1.minute.ago)

    KzPlans::TrialExpiryJob.perform_now

    expect(account.reload).to be_suspended
  end
end
