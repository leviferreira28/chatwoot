require 'rails_helper'

describe WhatsappQr::EvolutionGoClient do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'evolution_go') }
  let(:client) { described_class.new(connection) }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo-go.test', EVOLUTION_GO_API_KEY: 'go-server-key') { example.run }
  end

  it 'reads a 1:1 message, its media and the phone behind a LID chat' do
    event = client.parse_event(
      'event' => 'Message',
      'data' => { 'Info' => { 'ID' => 'XYZ1', 'Chat' => '123@lid', 'SenderAlt' => '5575999990000@s.whatsapp.net', 'IsFromMe' => false,
                              'PushName' => 'Maria' },
                  'Message' => { 'audioMessage' => { 'mimetype' => 'audio/ogg; codecs=opus' }, 'base64' => 'b2dn' } }
    )

    expect(event.kind).to eq(:message)
    expect(event.message).to include(id: 'XYZ1', phone: '5575999990000', from_me: false, push_name: 'Maria', text: nil)
    expect(event.message[:media]).to include(file_type: :audio, base64: 'b2dn', mime_type: 'audio/ogg')
  end

  it "reads a customer's reaction and the message it points at" do
    event = client.parse_event(
      'event' => 'Message',
      'data' => { 'Info' => { 'ID' => 'XYZ2', 'Chat' => '5575999990000@s.whatsapp.net', 'IsFromMe' => false },
                  'Message' => { 'reactionMessage' => { 'key' => { 'ID' => '3EB0OUT' }, 'text' => '👍' } } }
    )

    expect(event.message[:reaction]).to eq(emoji: '👍', target_id: '3EB0OUT')
  end

  it 'reads a location, current or shared in real time' do
    event = client.parse_event(
      'event' => 'Message',
      'data' => { 'Info' => { 'ID' => 'LOC1', 'Chat' => '5575999990000@s.whatsapp.net', 'IsFromMe' => false },
                  'Message' => { 'liveLocationMessage' => { 'degreesLatitude' => -11.66, 'degreesLongitude' => -39.0 } } }
    )

    expect(event.message[:location]).to eq(latitude: -11.66, longitude: -39.0, name: nil, address: nil)
  end

  it 'ignores group messages and reads the session number when it pairs' do
    expect(client.parse_event('event' => 'Message', 'data' => { 'Info' => { 'IsGroup' => true } }).kind).to eq(:ignored)

    event = client.parse_event('event' => 'PairSuccess', 'data' => { 'ID' => '5575988887777:12@s.whatsapp.net' })
    expect(event).to have_attributes(kind: :connected, phone_number: '5575988887777')
  end

  it 'sends text with the instance token' do
    stub_request(:post, 'http://evo-go.test/send/text')
      .with(body: { number: '5575999990000', text: 'Olá' }.to_json, headers: { 'apikey' => connection.instance_token })
      .to_return(status: 200, body: { data: { Info: { ID: '3EB0' } } }.to_json, headers: json)

    expect(client.send_text(number: '5575999990000', text: 'Olá')).to eq('3EB0')
  end

  it "reacts to the agent's own message, telling the engine it is ours" do
    stub_request(:post, 'http://evo-go.test/message/react')
      .with(body: { number: '5575999990000', id: '3EB0OUT', fromMe: true, reaction: '👍' }.to_json)
      .to_return(status: 200, body: { data: { Info: { ID: '3EB0RE' } } }.to_json, headers: json)

    expect(client.send_reaction(number: '5575999990000', message_id: '3EB0OUT', from_me: true, emoji: '👍')).to eq('3EB0RE')
  end

  it 'sends a contact card as a vCard' do
    stub_request(:post, 'http://evo-go.test/send/contact')
      .with(body: { number: '5575999990000', vcard: { fullName: 'Loja', phone: '557533330000' } }.to_json)
      .to_return(status: 200, body: { data: { Info: { ID: '3EB0CT' } } }.to_json, headers: json)

    expect(client.send_contact(number: '5575999990000', full_name: 'Loja', phone: '557533330000')).to eq('3EB0CT')
  end

  it 'creates the instance with the server key' do
    stub_request(:post, 'http://evo-go.test/instance/create').with(headers: { 'apikey' => 'go-server-key' })
                                                             .to_return(status: 200, body: { data: { id: 'go-uuid' } }.to_json, headers: json)

    expect(client.create_instance).to eq('go-uuid')
  end

  it 'checks whether a number has WhatsApp' do
    stub_request(:post, 'http://evo-go.test/user/check')
      .with(body: { number: ['5575999990000'] }.to_json)
      .to_return(status: 200, body: { data: { Users: [{ Query: '5575999990000', IsInWhatsapp: false }] } }.to_json, headers: json)

    expect(client.on_whatsapp?(number: '5575999990000')).to be(false)
  end
end
