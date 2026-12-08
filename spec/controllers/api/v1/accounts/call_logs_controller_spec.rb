require 'rails_helper'

RSpec.describe 'Call Logs API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/call_logs" }

  it 'logs the call in the conversation of the matching contact' do
    contact = create(:contact, account: account, phone_number: '+5575999318329')
    conversation = create(:conversation, account: account, contact: contact)

    post url, params: { phone: '75999318329', direction: 'outbound', status: 'answered', duration_seconds: 30 },
              headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('logged' => true, 'conversation_id' => conversation.display_id)
  end

  it 'rejects an unknown direction' do
    post url, params: { phone: '75999318329', direction: 'sideways', status: 'answered', duration_seconds: 30 },
              headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end
end
