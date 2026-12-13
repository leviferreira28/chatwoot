require 'rails_helper'

RSpec.describe Whatsapp::InteractiveMessage do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account, channel: build(:channel_api, account: account)) }
  let(:conversation) { create(:conversation, account: inbox.account, inbox: inbox) }
  let(:message) do
    build(:message, conversation: conversation, account: inbox.account, inbox: inbox, content: 'Veja sua fatura',
                    content_attributes: { 'kz_interactive' => interactive })
  end
  let(:interactive) { { 'type' => 'cta_url', 'label' => 'Abrir fatura', 'url' => 'https://kznet.com.br/fatura' } }

  it 'builds the link button for the official API' do
    expect(described_class.new(message).cloud_body).to eq(
      type: 'interactive',
      interactive: { type: 'cta_url', body: { text: 'Veja sua fatura' },
                     action: { name: 'cta_url', parameters: { display_text: 'Abrir fatura', url: 'https://kznet.com.br/fatura' } } }
    )
  end

  it 'writes the link as text for QR code sessions' do
    expect(described_class.new(message).text).to eq("Veja sua fatura\n\nAbrir fatura: https://kznet.com.br/fatura")
  end

  context 'with a location request' do
    let(:interactive) { { 'type' => 'location_request' } }

    it 'asks with the official button, and tells QR code sessions how to send the current location' do
      expect(described_class.new(message).cloud_body[:interactive]).to include(type: 'location_request_message')
      expect(described_class.new(message).text)
        .to eq("Veja sua fatura\n\n#{I18n.t('whatsapp_qr.location_request_steps')}")
    end
  end

  context 'with a location' do
    let(:interactive) { { 'type' => 'location', 'latitude' => '-12.97', 'longitude' => '-38.5', 'name' => 'Loja KzNet' } }

    it 'sends the pin officially and a maps link as text' do
      expect(described_class.new(message).cloud_body).to eq(
        type: 'location', location: { latitude: -12.97, longitude: -38.5, name: 'Loja KzNet' }
      )
      expect(described_class.new(message).text).to eq("Loja KzNet\nhttps://maps.google.com/?q=-12.97,-38.5")
    end
  end

  context 'with a contact card' do
    let(:interactive) { { 'type' => 'contact', 'name' => 'Suporte KzNet', 'phone' => '+55 75 9251-1474' } }

    it 'sends the card officially and the name and phone as text' do
      expect(described_class.new(message).cloud_body).to eq(
        type: 'contacts',
        contacts: [{ name: { formatted_name: 'Suporte KzNet', first_name: 'Suporte KzNet' },
                     phones: [{ phone: '+557592511474', wa_id: '557592511474', type: 'CELL' }] }]
      )
      expect(described_class.new(message).text).to eq("Suporte KzNet\n+55 75 9251-1474")
      expect(described_class.new(message).contact_card).to eq(name: 'Suporte KzNet', phone: '557592511474')
    end
  end

  it 'lists the options of buttons as text' do
    items = [{ 'title' => 'Financeiro', 'value' => 'fin' }, { 'title' => 'Suporte', 'value' => 'sup' }]
    buttons = build(:message, conversation: conversation, account: inbox.account, inbox: inbox, content: 'Escolha',
                              content_type: 'input_select', content_attributes: { 'items' => items })

    expect(described_class.new(buttons).text).to eq("Escolha\n\n1. Financeiro\n2. Suporte")
    expect(described_class.new(buttons)).to be_interactive
  end

  it 'turns the agent name signature into WhatsApp bold for QR code sessions' do
    signed = build(:message, conversation: conversation, account: account, inbox: inbox, content: "**Ângelo:**\nPor nada!")

    expect(described_class.new(signed).text).to eq("*Ângelo:*\nPor nada!")
  end

  context 'with a PIX code' do
    let(:pix_code) { '00020101021226180014br.gov.bcb.pix53039865802BR5918KZNET_TELECOM_LTDA6015Feira_de_Santan6304ABCD' }
    let(:interactive) { { 'type' => 'pix', 'code' => pix_code, 'amount' => 50.5, 'invoice_id' => 5 } }

    around do |example|
      key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
      ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
    end

    it 'gives the sessions the invoice text and the code for two messages' do
      expect(described_class.new(message).pix_copy).to eq(text: 'Veja sua fatura', code: pix_code)
    end

    it 'prefers the text that points to the next message over the button text' do
      with_text_body = interactive.merge('body' => 'Use o botão', 'text_body' => 'Copie o código abaixo')
      message.update!(content_attributes: { 'kz_interactive' => with_text_body })

      expect(described_class.new(message).pix_copy).to eq(text: 'Copie o código abaixo', code: pix_code)
    end

    it 'goes as text on the official API while the account has no PIX key' do
      expect(described_class.new(message).cloud_body).to be_nil
    end

    it 'sends order details with the copy-and-paste code once the PIX key is set' do
      account.create_hubsoft_setting!(base_url: 'https://api.kz.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                      username: 'api@kz', password: 'pass', pix_key: '12345678000199', pix_key_type: 'CNPJ')
      message.save!

      parameters = described_class.new(message).cloud_body.dig(:interactive, :action, :parameters)
      expect(parameters).to include(reference_id: "kzchat-#{message.id}", currency: 'BRL', total_amount: { value: 5050, offset: 100 })
      expect(parameters[:payment_settings].first[:pix_dynamic_code]).to eq(
        code: pix_code, merchant_name: 'KZNET_TELECOM_LTDA', key: '12345678000199', key_type: 'CNPJ'
      )
    end

    it 'puts the text without the code next to the button when the agent sent one' do
      account.create_hubsoft_setting!(base_url: 'https://api.kz.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                      username: 'api@kz', password: 'pass', pix_key: '12345678000199', pix_key_type: 'CNPJ')
      with_body = interactive.merge('body' => 'Use o botão abaixo')
      message.update!(content: "Fatura\n\n#{pix_code}", content_attributes: { 'kz_interactive' => with_body })
      pix = described_class.new(message)

      expect(pix.cloud_body.dig(:interactive, :body, :text)).to eq('Use o botão abaixo')
      expect(pix.pix_copy).to eq(text: 'Use o botão abaixo', code: pix_code)
    end
  end
end
