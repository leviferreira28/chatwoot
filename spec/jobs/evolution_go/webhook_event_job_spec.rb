require 'rails_helper'

RSpec.describe EvolutionGo::WebhookEventJob do
  include_context 'with Evolution Go encryption'

  let(:connection) { create(:evolution_go_connection, status: 'connecting') }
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

  it 'drops messages while the inbox carries an official inbox in hybrid mode' do
    official = create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false,
                                         account: connection.account)
    official.assign_hybrid_transport!(connection.inbox)

    described_class.perform_now(connection.id, message_payload)

    expect(connection.inbox.messages.count).to eq(0)
  end
end
