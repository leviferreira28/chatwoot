require 'rails_helper'

RSpec.describe Teams::OutOfOfficeMessageService do
  let(:account) { create(:account) }
  let(:team) do
    create(:team, account: account, business_hours_enabled: true, business_hours: [],
                  out_of_office_message: 'Nosso suporte volta amanhã às 8h')
  end
  let(:conversation) { create(:conversation, account: account, team: team, status: :open) }

  before do
    create(:message, conversation: conversation, message_type: :incoming, account: account, inbox: conversation.inbox)
  end

  it 'replies once while the team is closed' do
    described_class.new(conversation: conversation).perform
    described_class.new(conversation: conversation).perform

    templates = conversation.messages.template
    expect(templates.count).to eq(1)
    expect(templates.first.content).to eq('Nosso suporte volta amanhã às 8h')
  end

  it 'does nothing while the team is open' do
    team.update!(business_hours_enabled: false)

    expect { described_class.new(conversation: conversation).perform }.not_to change(Message, :count)
  end

  it 'does nothing while a bot handles the conversation' do
    conversation.update!(status: :pending)

    expect { described_class.new(conversation: conversation).perform }.not_to change(Message, :count)
  end

  # With the AI, the customer writes while the conversation is pending; the notice can only
  # go out once it opens (a customer message on an open conversation already sends it)
  context 'when the customer wrote while the AI had the conversation' do
    let(:conversation) { create(:conversation, account: account, team: team, status: :open).tap(&:pending!) }

    it 'does not interrupt an agent who just replied' do
      create(:message, conversation: conversation, message_type: :outgoing, account: account, inbox: conversation.inbox,
                       sender: create(:user, account: account))
      conversation.open!

      expect { described_class.new(conversation: conversation).perform }.not_to change(conversation.messages.template, :count).from(0)
    end

    it "replies right after the AI's hand-over message" do
      create(:message, :bot_message, conversation: conversation, account: account, inbox: conversation.inbox,
                                     content: 'Vou passar para a equipe.')
      conversation.open!

      expect { described_class.new(conversation: conversation).perform }.to change(conversation.messages.template, :count).from(0).to(1)
    end
  end
end
