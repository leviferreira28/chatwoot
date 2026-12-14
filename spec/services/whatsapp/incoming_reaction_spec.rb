require 'rails_helper'

describe Whatsapp::IncomingMessageService do
  before do
    stub_request(:post, 'https://waba.360dialog.io/v1/configs/webhook')
  end

  after do
    Redis::Alfred.scan_each(match: 'MESSAGE_SOURCE_KEY::*') { |key| Redis::Alfred.delete(key) }
  end

  let!(:whatsapp_channel) { create(:channel_whatsapp, sync_templates: false) }
  let(:wa_id) { '2423423243' }

  def reaction_params(id:, emoji:)
    {
      'contacts' => [{ 'profile' => { 'name' => 'Sojan Jose' }, 'wa_id' => wa_id }],
      'messages' => [{ 'from' => wa_id, 'id' => id, 'timestamp' => '1633034394', 'type' => 'reaction',
                       'reaction' => { 'message_id' => 'wamid.agent-reply', 'emoji' => emoji } }]
    }.with_indifferent_access
  end

  it 'keeps the customer reaction pointing at the message it reacts to' do
    described_class.new(inbox: whatsapp_channel.inbox, params: reaction_params(id: 'wamid.reaction', emoji: '👍')).perform

    message = whatsapp_channel.inbox.messages.last
    expect(message).to be_incoming
    expect(message.content).to eq('👍')
    expect(message.content_attributes['kz_interactive']).to eq('type' => 'reaction', 'message_id' => 'wamid.agent-reply')
  end

  it 'keeps a removed reaction as an empty one, so the bubble loses it' do
    described_class.new(inbox: whatsapp_channel.inbox, params: reaction_params(id: 'wamid.unreact', emoji: '')).perform

    expect(whatsapp_channel.inbox.messages.last.content).to be_blank
  end
end
