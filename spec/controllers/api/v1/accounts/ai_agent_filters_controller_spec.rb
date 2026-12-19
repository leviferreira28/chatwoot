require 'rails_helper'

RSpec.describe 'AI agent filters API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:url) { "/api/v1/accounts/#{account.id}/ai_agent_filters" }

  it 'creates the default filters once, even after they are deleted' do
    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].size).to eq(AiAgentFilter::DEFAULTS.size)

    account.ai_agent_filters.destroy_all
    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload']).to eq([])
  end

  it 'creates, updates and deletes a filter' do
    post url, params: { ai_agent_filter: { match_type: 'contains', pattern: 'Boleto', filter_action: 'reply', reply_text: 'Já te ajudo!',
                                           phones: ['(77) 99999-0000'] } },
              headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('pattern' => 'boleto', 'phones' => ['77999990000'])
    id = response.parsed_body['id']

    patch "#{url}/#{id}", params: { ai_agent_filter: { active: false } }, headers: admin.create_new_auth_token, as: :json
    expect(account.ai_agent_filters.find(id).active).to be(false)

    delete "#{url}/#{id}", headers: admin.create_new_auth_token, as: :json
    expect(account.ai_agent_filters.exists?(id)).to be(false)
  end

  it 'refuses a reply filter with no text' do
    post url, params: { ai_agent_filter: { match_type: 'exact', pattern: 'oi', filter_action: 'reply' } },
              headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end
end
