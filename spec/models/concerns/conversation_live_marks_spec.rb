require 'rails_helper'

# The KzNet marks of a conversation reach the open dashboards without reloading it
RSpec.describe Conversation do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:conversation) { create(:conversation, account: account, assignee: agent, status: :open) }

  before { allow(Rails.configuration.dispatcher).to receive(:dispatch).and_call_original }

  it 'announces the pending return when it is flagged and when it is cleared' do
    conversation.flag_callback!(note: 'resposta do técnico', user: agent)
    conversation.clear_callback!

    expect(Rails.configuration.dispatcher).to have_received(:dispatch)
      .with(Events::Types::CONVERSATION_UPDATED, anything, hash_including(conversation: conversation)).twice
  end

  it 'announces when the agent starts a conversation and when the customer is kept' do
    conversation.update!(additional_attributes: { 'awaiting_accept' => { 'since' => 1 } })
    conversation.accept!
    conversation.mark_loyalty!

    expect(Rails.configuration.dispatcher).to have_received(:dispatch)
      .with(Events::Types::CONVERSATION_UPDATED, anything, hash_including(conversation: conversation)).at_least(3).times
  end
end
