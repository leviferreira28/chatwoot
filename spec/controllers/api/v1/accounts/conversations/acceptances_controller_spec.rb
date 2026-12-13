require 'rails_helper'

RSpec.describe 'Conversation acceptance', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:other_agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :open) }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    create(:inbox_member, user: other_agent, inbox: inbox)
    conversation.update!(assignee: agent)
  end

  it 'lets the agent the conversation reached start it' do
    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/acceptance",
         headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).not_to be_awaiting_accept
    expect(response.parsed_body['additional_attributes']).not_to have_key('awaiting_accept')
  end

  it 'refuses another agent' do
    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/acceptance",
         headers: other_agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).to be_awaiting_accept
  end
end
