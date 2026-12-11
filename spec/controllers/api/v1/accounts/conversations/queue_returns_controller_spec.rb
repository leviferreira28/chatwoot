require 'rails_helper'

RSpec.describe 'Conversation queue return', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:support) { create(:team, account: account, name: 'suporte') }
  let(:billing) { create(:team, account: account, name: 'financeiro') }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    create(:team_member, team: billing, user: agent)
  end

  it 'sends the conversation back to the queue of the team it first came to' do
    conversation = create(:conversation, account: account, inbox: inbox, team: support)
    conversation.update!(team: billing, assignee: agent)

    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/queue_return", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).to have_attributes(assignee_id: nil, team_id: support.id, status: 'open')
  end
end
