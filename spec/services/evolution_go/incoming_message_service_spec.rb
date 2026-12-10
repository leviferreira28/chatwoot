require 'rails_helper'

describe EvolutionGo::IncomingMessageService do
  include_context 'with Evolution Go encryption'

  let(:connection) { create(:evolution_go_connection) }
  let(:inbox) { connection.inbox }

  def message_event(id: 'ABC123', from_me: false, message: { 'conversation' => 'Oi, estou sem internet' }, chat: '5575999990000@s.whatsapp.net')
    { 'Info' => { 'ID' => id, 'Chat' => chat, 'IsFromMe' => from_me, 'IsGroup' => false, 'PushName' => 'Maria' }, 'Message' => message }
  end

  it 'creates the contact, the conversation and the incoming message' do
    described_class.new(inbox: inbox, data: message_event).perform

    message = inbox.messages.last
    expect(message).to have_attributes(content: 'Oi, estou sem internet', source_id: 'ABC123', message_type: 'incoming')
    expect(message.sender).to have_attributes(name: 'Maria', phone_number: '+5575999990000')
    expect(message.conversation.contact_inbox.source_id).to eq('5575999990000')
  end

  it 'keeps the next message in the same open conversation' do
    described_class.new(inbox: inbox, data: message_event).perform
    described_class.new(inbox: inbox, data: message_event(id: 'ABC124')).perform

    expect(inbox.conversations.count).to eq(1)
    expect(inbox.messages.count).to eq(2)
  end

  it 'ignores a message it already has' do
    2.times { described_class.new(inbox: inbox, data: message_event).perform }

    expect(inbox.messages.count).to eq(1)
  end

  it 'records messages sent from the phone as outgoing, without sending them again' do
    described_class.new(inbox: inbox, data: message_event(from_me: true, message: { 'extendedTextMessage' => { 'text' => 'Já verifico' } })).perform

    message = inbox.messages.last
    expect(message).to have_attributes(content: 'Já verifico', message_type: 'outgoing', sender: nil)
    expect(message.content_attributes['external_echo']).to be(true)
  end

  it 'attaches media sent inline' do
    image = { 'imageMessage' => { 'caption' => 'Foto do roteador', 'mimetype' => 'image/jpeg' }, 'base64' => Base64.encode64('jpeg-bytes') }

    described_class.new(inbox: inbox, data: message_event(message: image)).perform

    message = inbox.messages.last
    expect(message.content).to eq('Foto do roteador')
    expect(message.attachments.first).to have_attributes(file_type: 'image')
    expect(message.attachments.first.file.download).to eq('jpeg-bytes')
  end

  it 'ignores group chats' do
    described_class.new(inbox: inbox, data: message_event(chat: '120363000000000000@g.us')).perform

    expect(inbox.messages.count).to eq(0)
  end
end
