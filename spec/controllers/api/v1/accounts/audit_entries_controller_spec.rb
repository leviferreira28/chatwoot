require 'rails_helper'

RSpec.describe 'Audit entries', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }

  before do
    create(:label, account: account, title: 'cobranca')
    Current.reset
  end

  it 'lists the changes to administrators, filtered by screen' do
    get "/api/v1/accounts/#{account.id}/audit_entries", params: { screen: 'label' }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['payload'].first).to include('action' => 'create', 'screen' => 'label', 'record_label' => 'cobranca')
  end

  it 'is not available to agents' do
    get "/api/v1/accounts/#{account.id}/audit_entries", headers: agent.create_new_auth_token

    expect(response).to have_http_status(:unauthorized)
  end
end
