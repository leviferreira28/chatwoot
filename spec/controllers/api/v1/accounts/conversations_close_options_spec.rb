require 'rails_helper'

RSpec.describe 'Conversation close options', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :open) }
  let(:url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/toggle_status" }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    create(:inbox_member, user: admin, inbox: inbox)
  end

  it 'closes directly without the satisfaction survey for an administrator' do
    post url, params: { status: 'resolved', close_mode: 'direct' }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).to be_resolved
    expect(conversation.additional_attributes['skip_csat']).to be(true)
  end

  it 'refuses the direct close to agents' do
    post url, params: { status: 'resolved', close_mode: 'direct' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(conversation.reload).to be_open
  end

  it 'lets agents close directly when the account allows it' do
    account.update!(agent_close_modes: %w[direct])

    post url, params: { status: 'resolved', close_mode: 'direct' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).to be_resolved
  end

  it 'refuses agents a close mode the account does not allow' do
    account.update!(agent_close_modes: %w[farewell])

    post url, params: { status: 'resolved', close_mode: 'default' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(conversation.reload).to be_open
  end

  it 'keeps every mode for administrators' do
    account.update!(agent_close_modes: %w[farewell])

    post url, params: { status: 'resolved', close_mode: 'default' }, headers: admin.create_new_auth_token, as: :json

    expect(conversation.reload).to be_resolved
  end

  it 'sends the farewell message and closes' do
    post url, params: { status: 'resolved', close_mode: 'farewell', farewell_message: 'Obrigado pelo contato!' },
              headers: agent.create_new_auth_token, as: :json

    expect(conversation.reload).to be_resolved
    expect(conversation.messages.outgoing.last.content).to eq('Obrigado pelo contato!')
    expect(conversation.additional_attributes['skip_csat']).to be(false)
  end

  it 'rejects a farewell close without the message' do
    post url, params: { status: 'resolved', close_mode: 'farewell' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'clears a previous direct close on a normal close' do
    conversation.update!(additional_attributes: { 'skip_csat' => true })

    post url, params: { status: 'resolved' }, headers: agent.create_new_auth_token, as: :json

    expect(conversation.reload.additional_attributes['skip_csat']).to be(false)
  end
end
