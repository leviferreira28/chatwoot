require 'rails_helper'

RSpec.describe 'Inbox archive API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo', status: 'connected') }
  let(:inbox) { connection.inbox }
  let(:account) { inbox.account }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:client) { instance_double(WhatsappQr::ZapoClient, can_pause?: true, pause: true, resume: true) }
  let(:url) { "/api/v1/accounts/#{account.id}/inboxes/#{inbox.id}/archive" }

  before { allow(WhatsappQr::Client).to receive(:for).and_return(client) }

  it 'archives the inbox keeping its conversations, and restores it still inactive' do
    conversation = create(:conversation, account: account, inbox: inbox)
    katia = account.ai_agents.create!(name: 'Katia', role: 'triagem')
    AiAgentInbox.create!(account: account, inbox: inbox, ai_agent: katia)

    patch url, params: { archived: true }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(inbox.reload).to have_attributes(archived_at: be_present, inactive_at: be_present)
    expect(connection.reload.status).to eq('paused')
    expect(inbox.ai_agent_inbox).to be_nil
    expect(Conversation.exists?(conversation.id)).to be(true)

    patch url, params: { archived: false }, headers: admin.create_new_auth_token, as: :json
    expect(inbox.reload).to have_attributes(archived_at: nil, inactive_at: be_present)
  end

  it 'takes a hybrid inbox back to sending on its own when its transport is archived' do
    official = create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
    official.update!(hybrid_transport_inbox_id: inbox.id)

    patch url, params: { archived: true }, headers: admin.create_new_auth_token, as: :json

    expect(official.reload.hybrid_transport_inbox_id).to be_nil
  end

  it 'is for administrators only' do
    patch url, params: { archived: true }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(inbox.reload.archived_at).to be_nil
  end
end
