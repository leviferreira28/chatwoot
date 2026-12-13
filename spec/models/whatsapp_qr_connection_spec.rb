require 'rails_helper'

RSpec.describe WhatsappQrConnection do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'connected') }

  it 'renews the inbox list of the agents when the session connects or drops' do
    allow(connection.account).to receive(:update_cache_key)

    connection.update!(status: 'disconnected')

    expect(connection.account).to have_received(:update_cache_key).with('inbox')
  end

  it 'leaves the inbox list alone when something else changes' do
    allow(connection.account).to receive(:update_cache_key)

    connection.update!(phone_number: '5575988887777')

    expect(connection.account).not_to have_received(:update_cache_key)
  end
end
