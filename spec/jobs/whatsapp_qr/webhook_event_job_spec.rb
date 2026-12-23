require 'rails_helper'

RSpec.describe WhatsappQr::WebhookEventJob do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'connecting') }
  let(:message_payload) do
    { 'event' => 'Message',
      'data' => { 'Info' => { 'ID' => 'XYZ1', 'Chat' => '5575999990000@s.whatsapp.net', 'IsFromMe' => false },
                  'Message' => { 'conversation' => 'Olá' } } }
  end

  it 'marks the session connected with its number' do
    described_class.perform_now(connection.id, { 'event' => 'PairSuccess', 'data' => { 'ID' => '5575988887777:12@s.whatsapp.net' } })

    expect(connection.reload).to have_attributes(status: 'connected', phone_number: '5575988887777')
  end

  it 'marks the session disconnected when WhatsApp logs it out' do
    connection.update!(status: 'connected')

    described_class.perform_now(connection.id, { 'event' => 'LoggedOut', 'data' => {} })

    expect(connection.reload.status).to eq('disconnected')
  end

  it 'creates the message in the inbox' do
    described_class.perform_now(connection.id, message_payload)

    expect(connection.inbox.messages.last.content).to eq('Olá')
  end

  it 'reads the events of an Evolution API session too' do
    connection.update!(provider: 'evolution_api')

    described_class.perform_now(connection.id, {
                                  'event' => 'messages.upsert',
                                  'data' => { 'key' => { 'id' => 'BAE1', 'remoteJid' => '5575999990000@s.whatsapp.net', 'fromMe' => false },
                                              'message' => { 'conversation' => 'Oi' } }
                                })

    expect(connection.inbox.messages.last).to have_attributes(content: 'Oi', source_id: 'BAE1')
  end

  it 'drops messages while the inbox carries an official inbox in hybrid mode' do
    official = create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false,
                                         account: connection.account)
    official.assign_hybrid_transport!(connection.inbox)

    described_class.perform_now(connection.id, message_payload)

    expect(connection.inbox.messages.count).to eq(0)
  end

  context 'when an official inbox has the same number' do
    let(:official) do
      create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false,
                                account: connection.account, phone_number: '+5575988887777')
    end

    before { connection.update!(phone_number: '5575988887777') }

    it 'drops messages while the official inbox is in use, so no second conversation opens' do
      official

      described_class.perform_now(connection.id, message_payload)

      expect(connection.inbox.messages.count).to eq(0)
    end

    it 'receives them as usual when the official inbox is inactivated' do
      official.inbox.update!(inactive_at: Time.current)

      described_class.perform_now(connection.id, message_payload)

      expect(connection.inbox.messages.last.content).to eq('Olá')
    end
  end
end
