require 'rails_helper'

RSpec.describe 'Conversation loyalty mark', type: :request do
  let(:account) { create(:account, settings: { 'loyalty_days' => 30 }) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }
  let(:url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/loyalty_mark" }

  before { create(:inbox_member, user: agent, inbox: inbox) }

  it 'refuses agents unless the account allows them' do
    post url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).not_to be_loyalty_marked
  end

  it 'lets the agent keep their customer when the account allows it, and undo it' do
    account.update!(settings: account.settings.merge('agents_mark_loyalty' => true))

    post url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    expect(conversation.reload).to be_loyalty_marked

    delete url, headers: agent.create_new_auth_token, as: :json
    expect(conversation.reload).not_to be_loyalty_marked
  end
end
