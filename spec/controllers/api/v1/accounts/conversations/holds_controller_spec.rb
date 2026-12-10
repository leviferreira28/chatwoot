require 'rails_helper'

RSpec.describe 'Conversation hold', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }
  let(:url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/hold" }

  before { create(:inbox_member, user: agent, inbox: inbox) }

  it 'puts the conversation on hold with the reason' do
    post url, params: { reason: 'Aguardando resposta do cliente' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload.additional_attributes['on_hold']).to include('reason' => 'Aguardando resposta do cliente', 'by_id' => agent.id)
  end

  it 'rejects an empty reason' do
    post url, params: { reason: ' ' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).not_to be_on_hold
  end

  it 'releases the hold' do
    conversation.put_on_hold!(reason: 'Aguardando técnico', user: agent)

    delete url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).not_to be_on_hold
  end
end
