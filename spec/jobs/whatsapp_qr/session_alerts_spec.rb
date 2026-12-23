require 'rails_helper'

RSpec.describe 'WhatsApp QR session alerts', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'connected', phone_number: '5571999990000') }
  let(:account) { connection.account }
  let!(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:other_agent) { create(:user, account: account, role: :agent) }

  before { create(:inbox_member, inbox: connection.inbox, user: agent) }

  it 'marks a session that drops by itself as lost and, a minute later, warns the inbox people and the administrators' do
    expect { connection.update!(status: 'disconnected') }.to have_enqueued_job(WhatsappQr::StatusAlertJob)
      .with(connection.id, 'lost', kind_of(Integer))
    expect(connection.reload.lost_at).to be_present

    expect { WhatsappQr::StatusAlertJob.perform_now(connection.id, 'lost', connection.lost_at.to_i) }
      .to have_enqueued_job(ActionCableBroadcastJob)
      .with(contain_exactly(admin.pubsub_token, agent.pubsub_token), 'whatsapp_qr.status_changed', hash_including(change: 'lost'))

    connection.update!(status: 'connected')
    expect(connection.reload.lost_at).to be_nil
  end

  it 'stays quiet about a drop that is back in seconds' do
    connection.update!(status: 'disconnected')
    lost_at = connection.reload.lost_at.to_i

    expect { connection.update!(status: 'connected') }.not_to have_enqueued_job(WhatsappQr::StatusAlertJob)
    expect { WhatsappQr::StatusAlertJob.perform_now(connection.id, 'lost', lost_at) }.not_to have_enqueued_job(ActionCableBroadcastJob)
  end

  it 'e-mails the administrators of the account when the session is lost' do
    connection.update!(status: 'disconnected')
    with_modified_env SMTP_ADDRESS: 'smtp.example.com' do
      expect { WhatsappQr::StatusAlertJob.perform_now(connection.id, 'lost') }
        .to have_enqueued_mail(AdministratorNotifications::WhatsappQrMailer, :session_lost)

      mail = AdministratorNotifications::WhatsappQrMailer.with(account: account).session_lost(connection.inbox, '5571999990000').message
      expect(mail.to).to contain_exactly(admin.email)
      expect(mail.body.encoded).to include(connection.inbox.name)
    end
  end

  it 'does not warn when an administrator logs the session out' do
    client = instance_double(WhatsappQr::EvolutionGoClient, logout: true, logged_in?: false)
    allow(connection).to receive(:client).and_return(client)

    expect { WhatsappQr::ConnectionStateService.new(connection: connection).logout }.not_to have_enqueued_job(WhatsappQr::StatusAlertJob)
    expect(connection.reload).to have_attributes(status: 'disconnected', lost_at: nil)
  end

  it 'drops the session after two failed checks of the watchdog' do
    client = instance_double(WhatsappQr::EvolutionGoClient, logged_in?: false)
    allow(WhatsappQr::Client).to receive(:for).and_return(client)
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)

    WhatsappQr::SessionWatchdogJob.perform_now
    expect(connection.reload.status).to eq('connected')

    WhatsappQr::SessionWatchdogJob.perform_now
    expect(connection.reload).to have_attributes(status: 'disconnected', lost_at: be_present)
  end

  it 'lists the sessions lost for over a minute to the banner, by inbox for agents' do
    connection.update!(status: 'disconnected')
    url = "/api/v1/accounts/#{account.id}/whatsapp_qr_alerts"
    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload']).to eq([])

    connection.update!(lost_at: 2.minutes.ago)

    get url, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('inbox_id')).to eq([connection.inbox_id])
    expect(response.parsed_body['can_reconnect']).to be(false)

    get url, headers: other_agent.create_new_auth_token, as: :json
    expect(response.parsed_body['payload']).to eq([])

    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['can_reconnect']).to be(true)
  end
end
