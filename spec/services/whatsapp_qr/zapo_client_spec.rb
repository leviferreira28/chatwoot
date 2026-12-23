require 'rails_helper'

describe WhatsappQr::ZapoClient do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo') }
  let(:client) { described_class.new(connection) }
  let(:base) { "http://zapo.test/instances/#{connection.instance_id}" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(ZAPO_URL: 'http://zapo.test', ZAPO_API_KEY: 'zapo-key') { example.run }
  end

  it 'creates the instance and connects it with the webhook, using the server key' do
    stub_request(:post, 'http://zapo.test/instances')
      .with(headers: { 'apikey' => 'zapo-key' })
      .to_return(status: 200, body: { id: 'abc' }.to_json, headers: json)
    connect = stub_request(:post, "#{base}/connect").with(body: { webhook_url: 'https://kz/webhooks/whatsapp_qr?token=t' }.to_json)
                                                    .to_return(status: 200, body: { ok: true }.to_json, headers: json)

    expect(client.create_instance).to eq('abc')
    client.connect(webhook_url: 'https://kz/webhooks/whatsapp_qr?token=t')
    expect(connect).to have_been_requested
  end

  it 'reads the session state and the QR code' do
    stub_request(:get, "#{base}/state").to_return(status: 200, body: { status: 'qr', qr: 'data:image/png;base64,AA' }.to_json, headers: json)

    expect(client.logged_in?).to be(false)
    expect(client.qr_code).to eq('data:image/png;base64,AA')
  end

  it 'sends text and media and returns the WhatsApp id' do
    stub_request(:post, "#{base}/send/text").with(body: { number: '5575999990000', text: 'Olá' }.to_json)
                                            .to_return(status: 200, body: { id: '3EB0AA' }.to_json, headers: json)
    stub_request(:post, "#{base}/send/media")
      .with(body: { number: '5575999990000', url: 'https://kz/f.pdf', file_type: 'file', filename: 'f.pdf' }.to_json)
      .to_return(status: 200, body: { id: '3EB0BB' }.to_json, headers: json)

    expect(client.send_text(number: '5575999990000', text: 'Olá')).to eq('3EB0AA')
    expect(client.send_media(number: '5575999990000', media: { url: 'https://kz/f.pdf', file_type: :file, filename: 'f.pdf' })).to eq('3EB0BB')
  end

  it 'turns a dropped session into an error the sender retries' do
    stub_request(:post, "#{base}/send/text").to_return(status: 409, body: { error: 'Connection Closed: not connected' }.to_json, headers: json)

    expect { client.send_text(number: '5575999990000', text: 'Olá') }.to raise_error(WhatsappQr::Error, /Connection Closed/)
  end

  it 'reads the gateway events' do
    message = client.parse_event(
      'event' => 'message',
      'data' => { 'id' => 'ABC', 'phone' => '5575999990000', 'from_me' => false, 'push_name' => 'Maria', 'text' => 'Boleto',
                  'media' => { 'file_type' => 'file', 'base64' => 'JVBE', 'mime_type' => 'application/pdf', 'filename' => 'b.pdf' } }
    )
    expect(message.message).to include(id: 'ABC', phone: '5575999990000', from_me: false, push_name: 'Maria', text: 'Boleto')
    expect(message.message[:media]).to include(file_type: :file, base64: 'JVBE', filename: 'b.pdf')

    expect(client.parse_event('event' => 'connected', 'data' => { 'phone' => '5575988887777' }))
      .to have_attributes(kind: :connected, phone_number: '5575988887777')
    expect(client.parse_event('event' => 'disconnected').kind).to eq(:disconnected)
  end

  it 'reads a location the customer sent' do
    message = client.parse_event(
      'event' => 'message',
      'data' => { 'id' => 'LOC', 'phone' => '5575999990000', 'location' => { 'latitude' => -11.66, 'longitude' => -39.01, 'name' => 'Casa' } }
    )

    expect(message.message[:location]).to eq(latitude: -11.66, longitude: -39.01, name: 'Casa', address: nil)
  end

  it 'asks the gateway whether a number has WhatsApp, and stays quiet without a verdict' do
    stub_request(:post, "#{base}/check-number").with(body: { number: '5575999990000' }.to_json)
                                                 .to_return(status: 200, body: { exists: false }.to_json, headers: json)
    expect(client.on_whatsapp?(number: '5575999990000')).to be(false)

    stub_request(:post, "#{base}/check-number").to_return(status: 500, body: { error: 'down' }.to_json, headers: json)
    expect(client.on_whatsapp?(number: '5575999990000')).to be_nil
  end
end
