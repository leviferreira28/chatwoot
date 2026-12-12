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

  it 'flags the return with its note and records it in the conversation' do
    post url, params: { note: 'Enviar orçamento da troca de plano' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload.additional_attributes['callback']).to include('note' => 'Enviar orçamento da troca de plano', 'by_id' => agent.id)
    expect(conversation.messages.activity.last.content).to include('Enviar orçamento da troca de plano')
  end

  it 'keeps the flag after the conversation is transferred and closed' do
    conversation.flag_callback!(note: 'Retornar com a data da visita', user: agent)

    conversation.update!(assignee: colleague)
    conversation.update!(status: :resolved)

    expect(conversation.reload).to be_callback_pending
  end

  it 'rejects an empty note' do
    post url, params: { note: ' ' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).not_to be_callback_pending
  end

  it 'clears the flag once the return is done' do
    conversation.flag_callback!(note: 'Retornar com a data da visita', user: agent)

    delete url, headers: colleague.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).not_to be_callback_pending
    expect(conversation.messages.activity.last.content).to include(colleague.available_name)
  end
end
