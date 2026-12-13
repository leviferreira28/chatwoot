require 'rails_helper'

describe WhatsappQr::MessageSender do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo') }
  let(:inbox) { connection.inbox }
  let(:contact) { create(:contact, account: inbox.account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, inbox: inbox, contact: contact) }
  let(:base) { "http://zapo.test/instances/#{connection.instance_id}" }
  let(:json) { { 'Content-Type' => 'application/json' } }
  let!(:customer_message) do
    create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :incoming, source_id: '3EB0IN')
  end

  around do |example|
    with_modified_env(ZAPO_URL: 'http://zapo.test', ZAPO_API_KEY: 'zapo-key') { example.run }
  end

  def send_message(message)
    described_class.new(connection: connection, phone: contact.phone_number, message: message).perform
  end

  it 'quotes the customer message a reply answers' do
    reply = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                             content: 'Certo', content_attributes: { in_reply_to: customer_message.id })
    request = stub_request(:post, "#{base}/send/text")
              .with(body: { number: '5575999990000', text: 'Certo', quoted: { id: '3EB0IN', from_me: false } }.to_json)
              .to_return(status: 200, body: { id: '3EB0OUT' }.to_json, headers: json)

    expect(send_message(reply)).to eq('3EB0OUT')
    expect(request).to have_been_requested
  end

  it 'reacts to the message instead of sending the emoji as text' do
    reaction = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                                content: '👍', content_attributes: { kz_interactive: { type: 'reaction', message_id: '3EB0IN' } })
    request = stub_request(:post, "#{base}/send/reaction")
              .with(body: { number: '5575999990000', message_id: '3EB0IN', from_me: false, emoji: '👍' }.to_json)
              .to_return(status: 200, body: { id: '3EB0RE' }.to_json, headers: json)

    send_message(reaction)

    expect(request).to have_been_requested
  end

  it 'sends a contact card as text when the engine has no contact call' do
    card = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                            content: 'Contato', content_attributes: { kz_interactive: { type: 'contact', name: 'Loja', phone: '+55 75 3333-0000' } })
    request = stub_request(:post, "#{base}/send/text")
              .with(body: { number: '5575999990000', text: "Loja\n+55 75 3333-0000" }.to_json)
              .to_return(status: 200, body: { id: '3EB0CT' }.to_json, headers: json)

    expect(send_message(card)).to eq('3EB0CT')
    expect(request).to have_been_requested
  end

  it "reacts to a message that came through the official API by the session's id inside the wamid" do
    official = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :incoming,
                                source_id: 'wamid.HBgMNTU3NTkyNTExNDc0FQIAEhgWM0VCMDY3RkZBQjk4NzA2RTY0NjUwMgA=')
    reaction = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                                content: '👍', content_attributes: { kz_interactive: { type: 'reaction', message_id: official.source_id } })
    request = stub_request(:post, "#{base}/send/reaction")
              .with(body: { number: '5575999990000', message_id: '3EB067FFAB98706E646502', from_me: false, emoji: '👍' }.to_json)
              .to_return(status: 200, body: { id: '3EB0RF' }.to_json, headers: json)

    send_message(reaction)

    expect(request).to have_been_requested
  end

  it 'sends a PIX code as the invoice text and then the code alone' do
    pix = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                           content: "PIX da sua fatura\n\n000201",
                           content_attributes: { kz_interactive: { type: 'pix', code: '000201', amount: 50 } })
    invoice = stub_request(:post, "#{base}/send/text").with(body: { number: '5575999990000', text: 'PIX da sua fatura' }.to_json)
                                                     .to_return(status: 200, body: { id: '3EB0TXT' }.to_json, headers: json)
    code = stub_request(:post, "#{base}/send/text").with(body: { number: '5575999990000', text: '000201' }.to_json)
                                                  .to_return(status: 200, body: { id: '3EB0PIX' }.to_json, headers: json)
    sender = described_class.new(connection: connection, phone: contact.phone_number, message: pix)

    expect(sender.perform).to eq('3EB0PIX')
    expect(sender.extra_transport_ids).to eq(['3EB0TXT'])
    expect(invoice).to have_been_requested
    expect(code).to have_been_requested
  end
end
