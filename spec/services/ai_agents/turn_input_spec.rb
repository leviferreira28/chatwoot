require 'rails_helper'

RSpec.describe AiAgents::TurnInput do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:agent) { account.ai_agents.create!(name: 'Júlia', role: 'comercial', tools: []) }
  let(:input) { described_class.new(conversation: conversation, session: AiAgents::Session.new(conversation), agent: agent) }

  def customer_says(content)
    create(:message, account: account, inbox: conversation.inbox, conversation: conversation, message_type: :incoming, content: content)
  end

  it 'gives the coordinates of a location the customer sent, for the location tools' do
    message = customer_says(nil)
    message.attachments.create!(account_id: account.id, file_type: :location, coordinates_lat: -11.6643, coordinates_long: -39.0076,
                                fallback_title: 'Praça da Matriz')

    expect(input.blocks).to include('[localização] latitude: -11.6643, longitude: -39.0076 (Praça da Matriz)')
  end

  it 'reads as many earlier messages as set in the general rules' do
    AgentToolSetting.for(account).update!(config: { 'historico_mensagens' => 10 })
    12.times { |index| customer_says("mensagem #{index}") }
    AiAgents::Session.new(conversation).answered!(conversation.messages.last.id)
    customer_says('nova')

    expect(input.messages.size).to eq(11)
  end

  it 'gives what the media analysis saw in an image' do
    message = customer_says(nil)
    attachment = message.attachments.new(account_id: account.id, file_type: :image, meta: { 'ai_description' => 'Comprovante de PIX de R$ 60,00' })
    attachment.file.attach(io: Rails.root.join('spec/assets/sample.png').open, filename: 'pix.png', content_type: 'image/png')
    attachment.save!

    expect(input.blocks).to include('[imagem] Comprovante de PIX de R$ 60,00')
  end
end
