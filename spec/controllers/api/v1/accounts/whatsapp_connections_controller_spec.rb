require 'rails_helper'

RSpec.describe 'WhatsApp connections API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'disconnected') }
  let(:account) { connection.account }
  let(:agent) { create(:user, account: account, role: :agent) }

  def api_inbox(attributes = {})
    create(:channel_api, account: account, webhook_url: nil).inbox.tap { |inbox| inbox.update!(attributes) if attributes.any? }
  end

  it 'lists the WhatsApp numbers with their status' do
    get "/api/v1/accounts/#{account.id}/whatsapp_connections", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expected = { 'inbox_id' => connection.inbox_id, 'name' => connection.inbox.name, 'status' => 'disconnected' }
    expect(response.parsed_body['payload']).to eq([expected])
  end

  it 'leaves out the paused, inactivated and archived channels' do
    paused = create(:whatsapp_qr_connection, status: 'paused', inbox: api_inbox)
    inactive = create(:whatsapp_qr_connection, status: 'disconnected', inbox: api_inbox(inactive_at: Time.current))
    archived = create(:whatsapp_qr_connection, status: 'disconnected', inbox: api_inbox(archived_at: Time.current))

    get "/api/v1/accounts/#{account.id}/whatsapp_connections", headers: agent.create_new_auth_token, as: :json

    listed = response.parsed_body['payload'].pluck('inbox_id')
    expect(listed).to eq([connection.inbox_id])
    expect(listed).not_to include(paused.inbox_id, inactive.inbox_id, archived.inbox_id)
  end
end
