require 'rails_helper'

describe WhatsappQr::EvolutionApiClient do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'evolution_api') }
  let(:client) { described_class.new(connection) }
  let(:name) { connection.instance_name }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(EVOLUTION_API_URL: 'http://evo-api.test', EVOLUTION_API_KEY: 'api-server-key') { example.run }
  end

  it 'reads a 1:1 message with its media' do
    event = client.parse_event(
      'event' => 'messages.upsert',
      'data' => { 'key' => { 'id' => 'BAE5', 'remoteJid' => '5575999990000@s.whatsapp.net', 'fromMe' => false }, 'pushName' => 'Maria',
                  'message' => { 'imageMessage' => { 'caption' => 'Roteador', 'mimetype' => 'image/jpeg' }, 'base64' => 'anBn' } }
    )

    expect(event.message).to include(id: 'BAE5', phone: '5575999990000', from_me: false, push_name: 'Maria', text: 'Roteador')
    expect(event.message[:media]).to include(file_type: :image, base64: 'anBn', mime_type: 'image/jpeg', filename: start_with('BAE5.'))
  end

  it 'reads the server acks of messages we sent as a receipt, and ignores pending ones and the customer side' do
    event = client.parse_event('event' => 'messages.update', 'data' => [
                                 { 'keyId' => 'BAE7', 'fromMe' => true, 'status' => 'SERVER_ACK' },
                                 { 'keyId' => 'BAE8', 'fromMe' => true, 'status' => 'PENDING' },
                                 { 'keyId' => 'BAE9', 'fromMe' => false, 'status' => 'READ' }
                               ])

    expect(event.kind).to eq(:receipt)
    expect(event.message).to eq(ids: ['BAE7'])
    expect(client.parse_event('event' => 'messages.update', 'data' => { 'keyId' => 'BAE8', 'fromMe' => true, 'status' => 'PENDING' }).kind)
      .to eq(:ignored)
  end

  it "reads a customer's reaction, empty when taken back" do
    event = client.parse_event(
      'event' => 'messages.upsert',
      'data' => { 'key' => { 'id' => 'BAE6', 'remoteJid' => '5575999990000@s.whatsapp.net', 'fromMe' => false },
                  'message' => { 'reactionMessage' => { 'key' => { 'id' => 'BAE5' }, 'text' => '' } } }
    )

    expect(event.message[:reaction]).to eq(emoji: '', target_id: 'BAE5')
  end

  it 'ignores groups and follows the connection state' do
    group = client.parse_event('event' => 'messages.upsert', 'data' => { 'key' => { 'remoteJid' => '1203@g.us' } })
    expect(group.kind).to eq(:ignored)

    open = client.parse_event('event' => 'connection.update', 'data' => { 'state' => 'open', 'wuid' => '5575988887777@s.whatsapp.net' })
    expect(open).to have_attributes(kind: :connected, phone_number: '5575988887777')
    expect(client.parse_event('event' => 'connection.update', 'data' => { 'state' => 'close' }).kind).to eq(:disconnected)
  end

  it 'sets the webhook and asks for the QR code when connecting' do
    webhook = stub_request(:post, "http://evo-api.test/webhook/set/#{name}")
              .with(body: { webhook: { enabled: true, url: 'https://chat.test/hook', byEvents: false, base64: true,
                                       events: %w[MESSAGES_UPSERT MESSAGES_UPDATE CONNECTION_UPDATE] } }.to_json,
                    headers: { 'apikey' => 'api-server-key' })
              .to_return(status: 200, body: {}.to_json, headers: json)
    stub_request(:get, "http://evo-api.test/instance/connect/#{name}")
      .to_return(status: 200, body: { base64: 'data:image/png;base64,QR' }.to_json, headers: json)

    client.connect(webhook_url: 'https://chat.test/hook')

    expect(webhook).to have_been_requested
    expect(client.qr_code).to eq('data:image/png;base64,QR')
  end

  it 'knows when the session is open' do
    stub_request(:get, "http://evo-api.test/instance/connectionState/#{name}")
      .to_return(status: 200, body: { instance: { state: 'open' } }.to_json, headers: json)

    expect(client.logged_in?).to be(true)
  end

  it 'sends text and voice notes' do
    stub_request(:post, "http://evo-api.test/message/sendText/#{name}")
      .with(body: { number: '5575999990000', text: 'Olá' }.to_json)
      .to_return(status: 201, body: { key: { id: 'BAE6' } }.to_json, headers: json)
    stub_request(:post, "http://evo-api.test/message/sendWhatsAppAudio/#{name}")
      .with(body: { number: '5575999990000', audio: 'https://chat.test/a.ogg' }.to_json)
      .to_return(status: 201, body: { key: { id: 'BAE7' } }.to_json, headers: json)

    expect(client.send_text(number: '5575999990000', text: 'Olá')).to eq('BAE6')
    expect(client.send_media(number: '5575999990000', media: { url: 'https://chat.test/a.ogg', file_type: 'audio' })).to eq('BAE7')
  end

  it 'sends a contact card' do
    stub_request(:post, "http://evo-api.test/message/sendContact/#{name}")
      .with(body: { number: '5575999990000', contact: [{ fullName: 'Loja', wuid: '557533330000', phoneNumber: '+557533330000' }] }.to_json)
      .to_return(status: 200, body: { key: { id: 'BAE5CT' } }.to_json, headers: json)

    expect(client.send_contact(number: '5575999990000', full_name: 'Loja', phone: '557533330000')).to eq('BAE5CT')
  end

  it 'shows the error the server gives' do
    stub_request(:post, "http://evo-api.test/message/sendText/#{name}")
      .to_return(status: 400, body: { status: 400, error: 'Bad Request', response: { message: ['Connection Closed'] } }.to_json, headers: json)

    expect { client.send_text(number: '5575999990000', text: 'Olá') }.to raise_error(WhatsappQr::Error, 'Connection Closed')
  end

  it 'checks whether a number has WhatsApp' do
    stub_request(:post, "http://evo-api.test/chat/whatsappNumbers/#{name}")
      .with(body: { numbers: ['5575999990000'] }.to_json)
      .to_return(status: 200, body: [{ exists: true, jid: '5575999990000@s.whatsapp.net' }].to_json, headers: json)

    expect(client.on_whatsapp?(number: '5575999990000')).to be(true)
  end
end
