require 'rails_helper'

RSpec.describe 'Channel sessions API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'connected', phone_number: '557581322012') }
  let(:account) { connection.account }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/channel_sessions" }

  it 'lists every channel with its connection status' do
    widget = create(:inbox, account: account)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    payload = response.parsed_body['payload'].index_by { |item| item['inbox_id'] }
    expect(payload[connection.inbox_id]).to include('status' => 'connected', 'phone_number' => '557581322012', 'provider' => connection.provider)
    expect(payload[widget.id]).to include('status' => 'connected', 'provider' => nil)
  end

  it 'shows a channel that needs reconnecting as disconnected' do
    email_inbox = create(:inbox, account: account, channel: create(:channel_email, account: account))
    email_inbox.channel.prompt_reauthorization!

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['payload'].find { |item| item['inbox_id'] == email_inbox.id }['status']).to eq('disconnected')
  end

  it 'is only for administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
