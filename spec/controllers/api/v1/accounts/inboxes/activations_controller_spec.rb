require 'rails_helper'

RSpec.describe 'Inbox activation API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo', status: 'connected') }
  let(:inbox) { connection.inbox }
  let(:account) { inbox.account }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:client) { instance_double(WhatsappQr::ZapoClient, can_pause?: true, pause: true, resume: true) }
  let(:url) { "/api/v1/accounts/#{account.id}/inboxes/#{inbox.id}/activation" }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:messages_url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/messages" }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    allow(WhatsappQr::Client).to receive(:for).and_return(client)
  end

  it 'pauses the WhatsApp QR session keeping its keys and reconnects without QR when reactivated' do
    expect { patch url, params: { active: false }, headers: admin.create_new_auth_token, as: :json }
      .not_to have_enqueued_job(WhatsappQr::StatusAlertJob)

    expect(client).to have_received(:pause)
    expect(inbox.reload.inactive_at).to be_present
    expect(connection.reload).to have_attributes(status: 'paused', lost_at: nil)

    patch url, params: { active: true }, headers: admin.create_new_auth_token, as: :json
    expect(client).to have_received(:resume)
    expect(inbox.reload.inactive_at).to be_nil
    expect(connection.reload.status).to eq('connecting')
  end

  it 'pauses an Evolution API session too, ignoring what it reports until reactivated' do
    evolution = create(:whatsapp_qr_connection, provider: 'evolution_api', status: 'connected')
    evolution_admin = create(:user, account: evolution.account, role: :administrator)
    allow(WhatsappQr::Client).to receive(:for).and_call_original

    patch "/api/v1/accounts/#{evolution.account.id}/inboxes/#{evolution.inbox_id}/activation",
          params: { active: false }, headers: evolution_admin.create_new_auth_token, as: :json
    WhatsappQr::WebhookEventJob.perform_now(evolution.id, { 'event' => 'connection.update', 'data' => { 'state' => 'open' } })

    expect(evolution.reload.status).to eq('paused')
  end

  it 'blocks replies from an inactive inbox but keeps private notes' do
    patch url, params: { active: false }, headers: admin.create_new_auth_token, as: :json

    post messages_url, params: { content: 'Olá' }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post messages_url, params: { content: 'Nota interna', private: true }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
  end

  it 'only lets administrators change it' do
    patch url, params: { active: false }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(inbox.reload.inactive_at).to be_nil
  end
end
