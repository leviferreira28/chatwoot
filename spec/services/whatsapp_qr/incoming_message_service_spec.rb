require 'rails_helper'

describe WhatsappQr::IncomingMessageService do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection) }
  let(:inbox) { connection.inbox }

  def message(**overrides)
    { id: 'ABC123', phone: '5575999990000', from_me: false, push_name: 'Maria', text: 'Oi, estou sem internet', media: nil }.merge(overrides)
  end

  it 'creates the contact, the conversation and the incoming message' do
    described_class.new(inbox: inbox, message: message).perform

    record = inbox.messages.last
    expect(record).to have_attributes(content: 'Oi, estou sem internet', source_id: 'ABC123', message_type: 'incoming')
    expect(record.sender).to have_attributes(name: 'Maria', phone_number: '+5575999990000')
    expect(record.conversation.contact_inbox.source_id).to eq('5575999990000')
  end

  it 'keeps the next message in the same open conversation and ignores repeats' do
    described_class.new(inbox: inbox, message: message).perform
    described_class.new(inbox: inbox, message: message).perform
    described_class.new(inbox: inbox, message: message(id: 'ABC124')).perform

    expect(inbox.conversations.count).to eq(1)
    expect(inbox.messages.count).to eq(2)
  end

  it 'gives the echo id to our own message still sending, instead of copying it' do
    conversation = create(:conversation, inbox: inbox, account: inbox.account)
    sent = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :template,
                            content: 'Não estamos em horário de atendimento agora.', source_id: nil)

    described_class.new(inbox: inbox, message: message(id: 'ECHO1', from_me: true, text: sent.content)).perform

    expect(inbox.messages.count).to eq(1)
    expect(sent.reload.source_id).to eq('ECHO1')
  end

  it 'records messages sent from the phone as outgoing, without sending them again' do
    described_class.new(inbox: inbox, message: message(from_me: true, text: 'Já verifico')).perform

    record = inbox.messages.last
    expect(record).to have_attributes(content: 'Já verifico', message_type: 'outgoing', sender: nil)
    expect(record.content_attributes['external_echo']).to be(true)
  end

  it 'keeps a customer reaction pointing at the message it reacts to' do
    reaction = { emoji: '❤️', target_id: 'AGENT1' }
    described_class.new(inbox: inbox, message: message(id: 'REACT1', text: nil, reaction: reaction)).perform

    record = inbox.messages.last
    expect(record).to be_incoming
    expect(record.content).to eq('❤️')
    expect(record.content_attributes['kz_interactive']).to eq('type' => 'reaction', 'message_id' => 'AGENT1')
  end

  it 'attaches media sent inline' do
    media = { file_type: :image, base64: Base64.encode64('jpeg-bytes'), mime_type: 'image/jpeg', filename: 'foto.jpg' }

    described_class.new(inbox: inbox, message: message(text: 'Foto do roteador', media: media)).perform

    attachment = inbox.messages.last.attachments.first
    expect(attachment).to have_attributes(file_type: 'image')
    expect(attachment.file.download).to eq('jpeg-bytes')
  end
end
