require 'rails_helper'

RSpec.describe ConversationTools::Protocol do
  let(:account) { create(:account) }

  it 'joins the opening date and the conversation number, like the dashboard' do
    conversation = create(:conversation, account: account, created_at: Time.zone.parse('2026-12-09 15:00 UTC'))

    expect(described_class.for(conversation)).to eq("20261209#{conversation.display_id.to_s.rjust(8, '0')}")
  end

  it 'keeps the protocol the bot saved on the conversation' do
    conversation = create(:conversation, account: account, custom_attributes: { 'protocolo' => '2026120400000077' })

    expect(described_class.for(conversation)).to eq('2026120400000077')
  end
end
