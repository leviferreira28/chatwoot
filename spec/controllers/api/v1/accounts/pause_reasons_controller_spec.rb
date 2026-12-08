require 'rails_helper'

RSpec.describe 'Pause Reasons API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/pause_reasons" }

  describe 'GET /pause_reasons' do
    before do
      create(:pause_reason, account: account, name: 'Almoço')
      create(:pause_reason, account: account, name: 'Antigo', active: false)
    end

    it 'shows only active reasons to agents' do
      get base_url, headers: agent.create_new_auth_token

      expect(response.parsed_body['payload'].pluck('name')).to eq(['Almoço'])
    end

    it 'shows every reason to administrators' do
      get base_url, headers: admin.create_new_auth_token

      expect(response.parsed_body['payload'].pluck('name')).to eq(%w[Almoço Antigo])
    end
  end

  describe 'POST /pause_reasons' do
    it 'lets administrators create a reason' do
      post base_url, params: { pause_reason: { name: 'Banheiro', max_duration_minutes: 10 } }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(PauseReason.find_by(account: account, name: 'Banheiro').max_duration_minutes).to eq(10)
    end

    it 'does not let agents create reasons' do
      post base_url, params: { pause_reason: { name: 'Banheiro' } }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'PATCH /pause_reasons/:id' do
    it 'lets administrators deactivate a reason' do
      reason = create(:pause_reason, account: account)

      patch "#{base_url}/#{reason.id}", params: { pause_reason: { active: false } }, headers: admin.create_new_auth_token, as: :json

      expect(reason.reload.active).to be(false)
    end
  end
end
