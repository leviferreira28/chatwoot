require 'rails_helper'

describe WhatsappQr::ContactAvatarService do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo') }
  let(:account) { connection.account }
  let(:official_inbox) { create(:channel_whatsapp, account: account, sync_templates: false, validate_provider_config: false).inbox }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999990000') }
  let(:base) { "http://zapo.test/instances/#{connection.instance_id}" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(ZAPO_URL: 'http://zapo.test', ZAPO_API_KEY: 'zapo-key') { example.run }
  end

  it 'brings the picture through the QR session, also for contacts of the official number' do
    stub_request(:get, "#{base}/profile-picture?number=5575999990000")
      .to_return(status: 200, body: { url: 'https://pps.whatsapp.net/v/levi.jpg' }.to_json, headers: json)

    expect { described_class.new(contact: contact, inbox: official_inbox).perform }
      .to have_enqueued_job(Avatar::AvatarFromUrlJob).with(contact, 'https://pps.whatsapp.net/v/levi.jpg')
    expect(described_class.recently_checked?(contact.reload)).to be(true)
  end

  it 'asks again only the next day when the picture is hidden' do
    request = stub_request(:get, "#{base}/profile-picture?number=5575999990000")
              .to_return(status: 200, body: { url: nil }.to_json, headers: json)

    2.times { described_class.new(contact: contact.reload, inbox: official_inbox).perform }

    expect(request).to have_been_requested.once
  end
end
