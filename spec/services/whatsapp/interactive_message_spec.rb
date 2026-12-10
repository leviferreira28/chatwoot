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

  context 'with a location' do
    let(:interactive) { { 'type' => 'location', 'latitude' => '-12.97', 'longitude' => '-38.5', 'name' => 'Loja KzNet' } }

    it 'sends the pin officially and a maps link as text' do
      expect(described_class.new(message).cloud_body).to eq(type: 'location',
                                                             location: { latitude: -12.97, longitude: -38.5, name: 'Loja KzNet' })
      expect(described_class.new(message).text).to eq("Loja KzNet\nhttps://maps.google.com/?q=-12.97,-38.5")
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
end
