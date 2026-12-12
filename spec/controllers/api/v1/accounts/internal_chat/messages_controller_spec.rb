require 'rails_helper'

RSpec.describe 'Internal chat messages API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:colleague) { create(:user, account: account, role: :agent) }
  let(:stranger) { create(:user, account: account, role: :agent) }
  let(:room) { InternalChat::RoomBuilder.new(account: account, user: agent).direct_with(colleague) }
  let(:url) { "/api/v1/accounts/#{account.id}/internal_chat/rooms/#{room.id}/messages" }

  it 'sends a message, broadcasts it to the room and lists it' do
    allow(ActionCableBroadcastJob).to receive(:perform_later)

    post url, params: { content: 'Pode olhar o ticket?' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(ActionCableBroadcastJob).to have_received(:perform_later).with(
      contain_exactly(agent.pubsub_token, colleague.pubsub_token),
      'internal_chat.message.created',
      hash_including(content: 'Pode olhar o ticket?')
    )

    get url, headers: colleague.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('content')).to eq(['Pode olhar o ticket?'])
  end

  it 'shares a conversation by its number' do
    conversation = create(:conversation, account: account)

    post url, params: { shared_conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['shared_conversation']).to include('id' => conversation.display_id)
  end

  it 'accepts file attachments' do
    file = fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png')

    post url, params: { attachments: [file] }, headers: agent.create_new_auth_token

    expect(response.parsed_body['attachments'].first).to include('filename' => 'avatar.png', 'content_type' => 'image/png')
  end

  it 'rejects an empty message' do
    post url, params: { content: '' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'hides rooms from agents who are not members' do
    get url, headers: stranger.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'replies to a message of the room and notifies only mentioned members of the room' do
    original = room.messages.create!(account: account, sender: colleague, content: 'Cliente ligou de novo')

    post url, params: { content: '@Maria já vi', reply_to_id: original.id, mentioned_user_ids: [colleague.id, stranger.id] },
              headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['reply_to']).to include('id' => original.id, 'content' => 'Cliente ligou de novo')
    expect(response.parsed_body['mentioned_user_ids']).to eq([colleague.id])
  end

  it 'lets the sender edit and delete their message, and no one else' do
    message = room.messages.create!(account: account, sender: agent, content: 'Reunião às 10')
    message_url = "#{url}/#{message.id}"

    patch message_url, params: { content: 'Reunião às 11' }, headers: colleague.create_new_auth_token, as: :json
    expect(response).to have_http_status(:forbidden)

    patch message_url, params: { content: 'Reunião às 11' }, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('content' => 'Reunião às 11', 'edited_at' => be_present)

    delete message_url, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('content' => nil, 'deleted' => true)
    expect(message.reload).to be_deleted
  end

  it 'toggles a reaction of the agent and broadcasts the change' do
    message = room.messages.create!(account: account, sender: colleague, content: 'Feito!')
    allow(ActionCableBroadcastJob).to receive(:perform_later)

    post "#{url}/#{message.id}/react", params: { emoji: '👍' }, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['reactions']).to eq('👍' => [agent.id])
    expect(ActionCableBroadcastJob).to have_received(:perform_later).with(anything, 'internal_chat.message.updated', anything)

    post "#{url}/#{message.id}/react", params: { emoji: '👍' }, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['reactions']).to eq({})
  end

  it 'searches the messages of the room' do
    room.messages.create!(account: account, sender: colleague, content: 'Protocolo 2026121201 resolvido')
    room.messages.create!(account: account, sender: colleague, content: 'Bom dia')

    get url, params: { q: 'protocolo' }, headers: agent.create_new_auth_token

    expect(response.parsed_body['payload'].pluck('content')).to eq(['Protocolo 2026121201 resolvido'])
  end
end
