require 'rails_helper'

RSpec.describe ConversationLoyalty do
  let(:account) { create(:account, settings: { 'loyalty_days' => 30 }) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }

  it "keeps the customer for the conversation's agent when it closes" do
    conversation.mark_loyalty!

    freeze_time do
      conversation.update!(status: :resolved)

      expect(conversation.reload).not_to be_loyalty_marked
      expect(conversation.contact.reload.loyal_agent_id).to eq(agent.id)
      expect(conversation.contact.additional_attributes['kz_loyalty']['until']).to eq(30.days.from_now.to_i)
    end
  end

  it 'lets the customer go once the period ends' do
    conversation.contact.keep_for_agent!(agent.id, 1.minute.ago)

    expect(conversation.contact.loyal_agent_id).to be_nil
  end

  it 'keeps nothing when the mark was removed' do
    conversation.mark_loyalty!
    conversation.unmark_loyalty!

    conversation.update!(status: :resolved)

    expect(conversation.contact.reload.loyal_agent_id).to be_nil
  end
end
