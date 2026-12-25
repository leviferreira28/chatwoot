require 'rails_helper'

RSpec.describe 'Quality audit settings API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:url) { "/api/v1/accounts/#{account.id}/quality_audit/setting" }
  let(:credential) { create(:credential, account: account, default_model: 'gpt-test') }

  before { account.enable_features!(:quality_audit) }

  it 'saves the audit settings, keeping only the account agents left out' do
    agent = create(:user, account: account, role: :agent)
    other = create(:user)

    patch url, params: { enabled: true, credential_id: credential.id, sample_size: 15, min_replies: 6, recipients: 'a@kznet.com.br, b@kznet.com.br',
                         excluded_user_ids: [agent.id, other.id], company_rules: 'Informar a fidelidade' },
               headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('enabled' => true, 'sample_size' => 15, 'excluded_user_ids' => [agent.id], 'default_model' => 'gpt-test')
  end

  it 'refuses to turn it on without a credential and refuses invalid recipients' do
    patch url, params: { enabled: true }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    patch url, params: { credential_id: credential.id, recipients: 'nao-e-email' }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'is only for administrators' do
    get url, headers: create(:user, account: account, role: :agent).create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
