require 'rails_helper'

RSpec.describe 'WhatsApp connections API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'disconnected') }
  let(:account) { connection.account }
  let(:agent) { create(:user, account: account, role: :agent) }

  it 'lists the WhatsApp numbers with their status' do
    get "/api/v1/accounts/#{account.id}/whatsapp_connections", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expected = { 'inbox_id' => connection.inbox_id, 'name' => connection.inbox.name, 'status' => 'disconnected' }
    expect(response.parsed_body['payload']).to eq([expected])
  end
end
