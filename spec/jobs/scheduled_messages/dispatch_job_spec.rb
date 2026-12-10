require 'rails_helper'

RSpec.describe ScheduledMessages::DispatchJob do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account) }
  let(:conversation) { create(:conversation, account: account) }

  def schedule(send_at)
    scheduled = ScheduledMessage.new(account: account, conversation: conversation, user: agent, content: 'Lembrete', send_at: send_at)
    scheduled.save!(validate: false)
    scheduled
  end

  it 'sends the due messages as the author and leaves the future ones' do
    due = schedule(1.minute.ago)
    later = schedule(1.hour.from_now)

    described_class.perform_now

    expect(due.reload).to be_sent
    expect(Message.find(due.message_id)).to have_attributes(content: 'Lembrete', sender: agent, message_type: 'outgoing')
    expect(later.reload).to be_pending
  end

  it 'does not send cancelled messages' do
    cancelled = schedule(1.minute.ago)
    cancelled.update_column(:status, ScheduledMessage.statuses[:cancelled]) # rubocop:disable Rails/SkipsModelValidations

    expect { described_class.perform_now }.not_to(change { conversation.messages.count })
  end
end
