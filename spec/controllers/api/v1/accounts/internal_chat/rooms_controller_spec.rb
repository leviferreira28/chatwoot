require 'rails_helper'

RSpec.describe 'Internal chat rooms API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent, display_name: 'Bruno') }
  let(:colleague) { create(:user, account: account, role: :agent, display_name: 'Maria') }
  let(:outsider) { create(:user, account: create(:account), role: :agent) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/internal_chat/rooms" }

  describe 'GET /rooms' do
    it 'always includes the general room of the account' do
      get base_url, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('room_type')).to eq(['general'])
    end

    it 'names a direct room after the other person and counts unread messages' do
      room = InternalChat::RoomBuilder.new(account: account, user: colleague).direct_with(agent)
      room.messages.create!(account: account, sender: colleague, content: 'Oi')

      get base_url, headers: agent.create_new_auth_token, as: :json

      direct = response.parsed_body['payload'].find { |data| data['room_type'] == 'direct' }
      expect(direct).to include('name' => 'Maria', 'unread_count' => 1)
    end

    it 'does not show rooms the agent is not part of' do
      InternalChat::RoomBuilder.new(account: account, user: colleague).group(name: 'N2', user_ids: [])

      get base_url, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('name')).not_to include('N2')
    end
  end

  describe 'POST /rooms' do
    it 'reuses the existing direct room between two agents' do
      2.times { post base_url, params: { room_type: 'direct', user_id: colleague.id }, headers: agent.create_new_auth_token, as: :json }

      expect(InternalChat::Room.where(room_type: :direct).count).to eq(1)
    end

    it 'creates a group with the creator and the chosen members of the account only' do
      post base_url, params: { room_type: 'group', name: 'Suporte N2', user_ids: [colleague.id, outsider.id] },
                     headers: agent.create_new_auth_token, as: :json

      room = InternalChat::Room.where(room_type: :group).last
      expect(room.users).to contain_exactly(agent, colleague)
    end

    it 'rejects an unknown room type' do
      post base_url, params: { room_type: 'general' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'POST /rooms/:id/read' do
    it 'clears the unread count' do
      room = InternalChat::RoomBuilder.new(account: account, user: colleague).direct_with(agent)
      room.messages.create!(account: account, sender: colleague, content: 'Oi')

      post "#{base_url}/#{room.id}/read", headers: agent.create_new_auth_token, as: :json
      get base_url, headers: agent.create_new_auth_token, as: :json

      direct = response.parsed_body['payload'].find { |data| data['id'] == room.id }
      expect(direct['unread_count']).to eq(0)
    end

    it 'tells the colleague when the room was read, for the seen ticks' do
      room = InternalChat::RoomBuilder.new(account: account, user: colleague).direct_with(agent)
      allow(ActionCableBroadcastJob).to receive(:perform_later)

      post "#{base_url}/#{room.id}/read", headers: agent.create_new_auth_token, as: :json

      expect(ActionCableBroadcastJob).to have_received(:perform_later)
        .with([colleague.pubsub_token], 'internal_chat.room.read', hash_including(room_id: room.id, user_id: agent.id))
      get "#{base_url}/#{room.id}", headers: colleague.create_new_auth_token, as: :json
      expect(response.parsed_body['read_receipts'][agent.id.to_s]).to be_present
    end
  end
end
