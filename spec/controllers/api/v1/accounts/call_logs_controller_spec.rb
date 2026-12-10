require 'rails_helper'

RSpec.describe 'Call Logs API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:url) { "/api/v1/accounts/#{account.id}/call_logs" }
  let(:call_params) do
    { phone: '75999318329', direction: 'outbound', status: 'answered', duration_seconds: 30, started_at: 2.minutes.ago.to_i }
  end

  describe 'POST /call_logs' do
    it 'logs the call in the conversation of the matching contact' do
      contact = create(:contact, account: account, phone_number: '+5575999318329')
      conversation = create(:conversation, account: account, contact: contact)

      post url, params: call_params, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body).to eq('logged' => true, 'conversation_id' => conversation.display_id)
      expect(CallLog.last).to have_attributes(user_id: agent.id, account_id: account.id, duration_seconds: 30)
    end

    it 'rejects an unknown direction' do
      post url, params: call_params.merge(direction: 'sideways'), headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'rejects a start time in the future' do
      post url, params: call_params.merge(started_at: 1.hour.from_now.to_i), headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(CallLog.count).to eq(0)
    end
  end

  describe 'GET /call_logs' do
    def create_call_log(user:, **attributes)
      CallLog.create!({ account: account, user: user, phone: '75999318329', direction: :inbound, status: :answered,
                        duration_seconds: 10, started_at: 1.hour.ago }.merge(attributes))
    end

    it 'lists the calls of the period for administrators, filtered by agent and status' do
      missed = create_call_log(user: agent, status: :missed, duration_seconds: 0)
      create_call_log(user: agent)
      create_call_log(user: admin, status: :missed)
      create_call_log(user: agent, status: :missed, started_at: 10.days.ago)
      create_call_log(user: create(:user), account: create(:account), status: :missed)

      get url, params: { user_id: agent.id, status: 'missed' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['payload'].pluck('id')).to eq([missed.id])
      expect(response.parsed_body['payload'].first).to include('user_name' => agent.available_name, 'status' => 'missed')
    end

    it 'is not available to agents' do
      get url, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it 'rejects an unknown status filter' do
      get url, params: { status: 'busy' }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'GET /call_logs/recent' do
    it "lists only the agent's own calls, newest first" do
      older = CallLog.create!(account: account, user: agent, phone: '75999318329', direction: :inbound, status: :missed,
                              duration_seconds: 0, started_at: 2.hours.ago)
      newer = CallLog.create!(account: account, user: agent, phone: '75988887777', direction: :outbound, status: :answered,
                              duration_seconds: 42, started_at: 10.minutes.ago)
      CallLog.create!(account: account, user: admin, phone: '75911112222', direction: :inbound, status: :answered,
                      duration_seconds: 5, started_at: 5.minutes.ago)

      get "#{url}/recent", headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['payload'].pluck('id')).to eq([newer.id, older.id])
    end
  end
end
