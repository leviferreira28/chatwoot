require 'rails_helper'

RSpec.describe 'Hybrid mode API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:transport) { create(:whatsapp_qr_connection) }
  let(:account) { transport.account }
  let(:official) do
    create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
  end
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:url) { "/api/v1/accounts/#{account.id}/inboxes/#{official.inbox.id}/hybrid_mode" }

  it 'lists the unofficial inboxes it can send through' do
    get url, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq(
      'transport_inbox_id' => nil,
      'options' => [{ 'id' => transport.inbox_id, 'name' => transport.inbox.name, 'status' => 'connected' }]
    )
  end

  it 'turns hybrid mode on and off' do
    patch url, params: { transport_inbox_id: transport.inbox_id }, headers: admin.create_new_auth_token, as: :json
    expect(official.reload.hybrid_transport_inbox_id).to eq(transport.inbox_id)

    patch url, params: { transport_inbox_id: nil }, headers: admin.create_new_auth_token, as: :json
    expect(official.reload.hybrid_transport_inbox_id).to be_nil
  end

  it 'renews the cached inbox list, where the unofficial inbox stops being offered to start conversations' do
    official
    expect do
      travel(1.minute) { patch url, params: { transport_inbox_id: transport.inbox_id }, headers: admin.create_new_auth_token, as: :json }
    end.to(change { account.reload.cache_keys[:inbox] })

    get "/api/v1/accounts/#{account.id}/inboxes", headers: admin.create_new_auth_token, as: :json
    transport_data = response.parsed_body['payload'].find { |inbox| inbox['id'] == transport.inbox_id }
    expect(transport_data['hybrid_transport']).to be(true)
  end

  it 'refuses a transport that has an AI agent answering on it' do
    katia = account.ai_agents.create!(name: 'Katia', role: 'triagem')
    AiAgentInbox.create!(account: account, inbox: transport.inbox, ai_agent: katia)

    patch url, params: { transport_inbox_id: transport.inbox_id }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to eq(I18n.t('ai_agents.channels.transport_with_agent', channel: transport.inbox.name))
    expect(official.reload.hybrid_transport_inbox_id).to be_nil
  end

  it 'refuses an inbox that is not an unofficial WhatsApp' do
    api_inbox = create(:channel_api, account: account).inbox

    patch url, params: { transport_inbox_id: api_inbox.id }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(official.reload.hybrid_transport_inbox_id).to be_nil
  end

  it 'turns hybrid mode off when the unofficial inbox is deleted' do
    official.assign_hybrid_transport!(transport.inbox)

    transport.inbox.destroy!

    expect(official.reload.hybrid_transport_inbox_id).to be_nil
  end
end
