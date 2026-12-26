require 'rails_helper'

RSpec.describe Contracts::SignedNotifier do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent) }

  before { create(:inbox_member, inbox: inbox, user: agent) }

  it "notifies the conversation's agent with the contract and the signer" do
    described_class.new(conversation, 'Termo SCM Fibra', 'Maria Souza').perform

    notification = agent.notifications.last
    expect(notification).to have_attributes(notification_type: 'contract_signed', primary_actor: conversation)
    expect(notification.push_message_body).to eq(I18n.t('notifications.contract_signed', signer: 'Maria Souza', contract: 'Termo SCM Fibra'))
    expect(notification.push_message_title).to include("##{conversation.display_id}")
  end

  it 'notifies the administrators when the conversation has no agent nor team' do
    admin = create(:user, account: account, role: :administrator)
    conversation.update!(assignee: nil)

    described_class.new(conversation, 'Termo SCM Fibra', nil).perform

    expect(admin.notifications.last).to have_attributes(notification_type: 'contract_signed')
    expect(agent.notifications.where(notification_type: 'contract_signed')).to be_empty
  end
end
