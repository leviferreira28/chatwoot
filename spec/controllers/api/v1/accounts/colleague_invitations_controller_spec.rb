require 'rails_helper'

RSpec.describe 'Colleague invitations API', type: :request do
  let(:account) { create(:account) }
  let(:inviter) { create(:user, account: account, role: :agent) }
  let(:colleague) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: inviter) }
  let(:conversation_url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/colleague_invitations" }
  let(:mine_url) { "/api/v1/accounts/#{account.id}/colleague_invitations" }

  before do
    create(:inbox_member, user: inviter, inbox: inbox)
  end

  def invite
    post conversation_url, params: { user_ids: [colleague.id] }, headers: inviter.create_new_auth_token, as: :json
    ColleagueInvitation.last
  end

  it 'invites a colleague with the account time limit (30 minutes by default) and notes it' do
    freeze_time do
      invitation = invite

      expect(response).to have_http_status(:ok)
      expect(invitation).to be_pending
      expect(invitation.expires_at).to eq(30.minutes.from_now)
      expect(conversation.messages.activity.last.content).to include(colleague.available_name)
    end
  end

  it 'uses the time limit set for the account' do
    account.update!(colleague_invite_minutes: 10)

    freeze_time { expect(invite.expires_at).to eq(10.minutes.from_now) }
  end

  it 'does not invite the same colleague twice while waiting' do
    invite

    post conversation_url, params: { user_ids: [colleague.id] }, headers: inviter.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(ColleagueInvitation.count).to eq(1)
  end

  it 'lets the colleague see, accept and then open the conversation' do
    invitation = invite

    get mine_url, headers: colleague.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('id')).to eq([invitation.id])

    post "#{mine_url}/#{invitation.id}/accept", headers: colleague.create_new_auth_token, as: :json

    expect(invitation.reload).to be_accepted
    expect(conversation.conversation_participants.pluck(:user_id)).to include(colleague.id)
    get "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}", headers: colleague.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
  end

  it 'keeps the accepted conversation in the guest Andamento list, until they leave it' do
    invitation = invite
    post "#{mine_url}/#{invitation.id}/accept", headers: colleague.create_new_auth_token, as: :json

    expect(conversation.reload.additional_attributes['invited_agent_ids']).to eq([colleague.id])
    get "/api/v1/accounts/#{account.id}/conversations", params: { assignee_type: 'me', status: 'open' },
                                                         headers: colleague.create_new_auth_token, as: :json
    expect(response.parsed_body['data']['payload'].pluck('id')).to eq([conversation.display_id])
    expect(response.parsed_body['data']['meta']['mine_count']).to eq(1)

    conversation.conversation_participants.find_by(user_id: colleague.id).destroy!
    expect(conversation.reload.additional_attributes['invited_agent_ids']).to eq([])
    get "/api/v1/accounts/#{account.id}/conversations", params: { assignee_type: 'me', status: 'open' },
                                                         headers: colleague.create_new_auth_token, as: :json
    expect(response.parsed_body['data']['payload']).to be_empty
  end

  it 'keeps an invited colleague with inbox access from writing until they accept' do
    create(:inbox_member, user: colleague, inbox: inbox)
    invitation = invite
    messages_url = "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/messages"

    post messages_url, params: { content: 'Oi', private: true }, headers: colleague.create_new_auth_token, as: :json
    expect(response).to have_http_status(:forbidden)

    post "#{mine_url}/#{invitation.id}/accept", headers: colleague.create_new_auth_token, as: :json
    post messages_url, params: { content: 'Oi', private: true }, headers: colleague.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
  end

  it 'lets the colleague decline, without joining' do
    invitation = invite

    post "#{mine_url}/#{invitation.id}/decline", headers: colleague.create_new_auth_token, as: :json

    expect(invitation.reload).to be_declined
    expect(conversation.conversation_participants.pluck(:user_id)).not_to include(colleague.id)
  end

  it 'does not let someone else answer the invitation' do
    invitation = invite

    post "#{mine_url}/#{invitation.id}/accept", headers: inviter.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
    expect(invitation.reload).to be_pending
  end

  it 'lets who invited cancel it' do
    invitation = invite

    delete "#{conversation_url}/#{invitation.id}", headers: inviter.create_new_auth_token, as: :json

    expect(invitation.reload).to be_cancelled
  end

  it 'cancels by itself when the time runs out' do
    invitation = invite

    travel 31.minutes do
      ColleagueInvitations::ExpireJob.perform_now
    end

    expect(invitation.reload).to be_expired
    expect(conversation.messages.activity.last.content).to include('expir').or include('expired')
  end

  it 'cancels the invitations still waiting when the conversation is resolved' do
    invitation = invite

    conversation.update!(status: :resolved)

    expect(invitation.reload).to be_cancelled
  end
end
