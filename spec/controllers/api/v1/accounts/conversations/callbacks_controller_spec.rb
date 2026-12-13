require 'rails_helper'

RSpec.describe 'Conversation pending return', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:colleague) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }
  let(:url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/callback" }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    create(:inbox_member, user: colleague, inbox: inbox)
  end

  it 'keeps the flag after the conversation is transferred and closed' do
    conversation.flag_callback!(note: 'Retornar com a data da visita', user: agent)

    conversation.update!(assignee: colleague)
    conversation.update!(status: :resolved)

    expect(conversation.reload).to be_callback_pending
  end

  it 'clears the flag once the return is done' do
    conversation.flag_callback!(note: 'Retornar com a data da visita', user: agent)

    delete url, headers: colleague.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).not_to be_callback_pending
    expect(conversation.messages.activity.last.content).to include(colleague.available_name)
  end

  it 'finishes the appointment that flagged the return' do
    appointment = create(:appointment, account: account, user: agent, contact: conversation.contact, conversation: conversation)
    expect(conversation.reload).to be_callback_pending

    delete url, headers: colleague.create_new_auth_token, as: :json

    expect(appointment.reload).to be_done
    expect(conversation.reload).not_to be_callback_pending
  end
end
