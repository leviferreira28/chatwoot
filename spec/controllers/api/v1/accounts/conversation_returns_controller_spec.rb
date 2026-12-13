require 'rails_helper'

RSpec.describe 'Conversation returns report', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }

  before do
    ConversationReturn.record!(conversation: conversation, user_id: agent.id, kind: 'manual', reason: 'Outro setor', returned_by: agent)
    ConversationReturn.record!(conversation: conversation, user_id: agent.id, kind: 'timeout')
  end

  it 'lists the returns of the period for administrators' do
    get "/api/v1/accounts/#{account.id}/conversation_returns", params: { kind: 'manual' }, headers: administrator.create_new_auth_token

    expect(response).to have_http_status(:ok)
    payload = response.parsed_body['payload']
    expect(payload.size).to eq(1)
    expect(payload.first).to include(
      'kind' => 'manual', 'reason' => 'Outro setor', 'user_name' => agent.available_name, 'conversation_id' => conversation.display_id
    )
  end

  it 'is not available to agents' do
    get "/api/v1/accounts/#{account.id}/conversation_returns", headers: agent.create_new_auth_token

    expect(response).to have_http_status(:unauthorized)
  end
end
