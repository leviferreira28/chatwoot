require 'rails_helper'

RSpec.describe 'Conversation folders API', type: :request do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:colleague) { create(:user, account: account, role: :agent) }
  let(:outsider) { create(:user, account: account, role: :agent) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/conversation_folders" }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    create(:inbox_member, user: colleague, inbox: inbox)
  end

  it 'creates a folder shared with an agent and a team' do
    team = create(:team, account: account)
    post base_url, params: { name: 'Instalações', color: 'teal', shared_user_ids: [colleague.id], shared_team_ids: [team.id] },
                   headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    folder = ConversationFolder.last
    expect(folder.user).to eq(agent)
    expect(response.parsed_body).to include('name' => 'Instalações', 'is_owner' => true,
                                            'shared_user_ids' => [colleague.id], 'shared_team_ids' => [team.id])
  end

  it 'lists the own folders and the shared ones, but not the others' do
    own = create(:conversation_folder, account: account, user: agent, name: 'Minha')
    shared = create(:conversation_folder, account: account, user: colleague, name: 'Do colega')
    shared.share_with!(user_ids: [agent.id], team_ids: [])
    create(:conversation_folder, account: account, user: outsider, name: 'Privada')

    get base_url, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body.pluck('id')).to contain_exactly(own.id, shared.id)
  end

  it 'adds and removes conversations by display id, and lists them in the folder' do
    folder = create(:conversation_folder, account: account, user: agent)

    post "#{base_url}/#{folder.id}/conversations", params: { conversation_ids: [conversation.display_id] },
                                                    headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('added' => 1, 'conversation_ids' => [conversation.display_id])

    get "/api/v1/accounts/#{account.id}/conversations", params: { folder_id: folder.id, assignee_type: 'all' },
                                                         headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['data']['payload'].pluck('id')).to eq([conversation.display_id])

    delete "#{base_url}/#{folder.id}/conversations", params: { conversation_ids: [conversation.display_id] },
                                                      headers: agent.create_new_auth_token, as: :json
    expect(folder.items.count).to eq(0)
  end

  it 'does not add conversations the agent cannot see' do
    folder = create(:conversation_folder, account: account, user: outsider)

    post "#{base_url}/#{folder.id}/conversations", params: { conversation_ids: [conversation.display_id] },
                                                    headers: outsider.create_new_auth_token, as: :json

    expect(response.parsed_body['added']).to eq(0)
  end

  it 'lets only the creator rename or delete a shared folder' do
    folder = create(:conversation_folder, account: account, user: colleague, name: 'Do colega')
    folder.share_with!(user_ids: [agent.id], team_ids: [])

    patch "#{base_url}/#{folder.id}", params: { name: 'Outro nome' }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    delete "#{base_url}/#{folder.id}", headers: agent.create_new_auth_token, as: :json
    expect(ConversationFolder.exists?(folder.id)).to be(true)

    delete "#{base_url}/#{folder.id}", headers: colleague.create_new_auth_token, as: :json
    expect(ConversationFolder.exists?(folder.id)).to be(false)
  end

  it 'does not show a folder to someone it was not shared with' do
    folder = create(:conversation_folder, account: account, user: colleague)

    get "/api/v1/accounts/#{account.id}/conversations", params: { folder_id: folder.id },
                                                         headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
  end
end
