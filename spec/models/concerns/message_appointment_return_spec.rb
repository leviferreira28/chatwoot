require 'rails_helper'

RSpec.describe MessageAppointmentReturn do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:conversation) { create(:conversation, account: account, assignee: agent) }

  def reply(**attributes)
    create(:message, conversation: conversation, account: account, inbox: conversation.inbox, message_type: :outgoing,
                     sender: agent, content: 'Retornando', **attributes)
  end

  it 'finishes the return when the agent writes to the customer after the scheduled time' do
    appointment = create(:appointment, account: account, user: agent, contact: conversation.contact, conversation: conversation,
                                       due_at: 5.minutes.ago)

    reply

    expect(appointment.reload).to be_done
    expect(conversation.reload).not_to be_callback_pending
  end

  it 'keeps the return pending for replies before the time and for private notes' do
    appointment = create(:appointment, account: account, user: agent, contact: conversation.contact, conversation: conversation,
                                       due_at: 1.hour.from_now)

    reply
    travel_to(2.hours.from_now) { reply(private: true) }

    expect(appointment.reload).to be_pending
    expect(conversation.reload).to be_callback_pending
  end
end
