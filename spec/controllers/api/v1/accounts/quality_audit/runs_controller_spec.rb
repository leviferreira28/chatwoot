require 'rails_helper'

RSpec.describe 'Quality audit runs API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/quality_audit/runs" }

  before { account.enable_features!(:quality_audit) }

  describe 'POST runs ("Auditar agora")' do
    it 'starts the chosen month, drawing its conversations and queueing one audit each' do
      ready_quality_audit(account, min_replies: 1)
      audited_conversation(account, { agent => 1 }, last_message_at: Time.zone.parse('2026-11-10 12:00'))

      travel_to Time.zone.parse('2026-12-25 12:00') do
        expect do
          post url, params: { month: '2026-11' }, headers: admin.create_new_auth_token, as: :json
        end.to have_enqueued_job(QualityAudit::ItemJob)
      end

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('period_start' => '2026-11-01', 'status' => 'running', 'items_count' => 1)
    end

    it 'asks for the credential first and is only for administrators' do
      post url, params: { month: '2026-11' }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      post url, params: { month: '2026-11' }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'GET runs/:id' do
    let(:run) { account.quality_audit_runs.create!(period_start: Date.new(2026, 11, 1), period_end: Date.new(2026, 11, 30), status: 'finished') }

    before do
      conversation = audited_conversation(account, { agent => 2 })
      run.items.create!(account_id: account.id, conversation_id: conversation.id, user_id: agent.id, status: 'done', score: 95,
                        classification: 'Excelente', result: { 'criterios' => [{ 'criterio' => 'Cordialidade', 'classificacao' => 'CONFORME' }] })
    end

    it 'shows the month to a permission group that may see the audit report, not to other agents' do
      get "#{url}/#{run.id}", headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unauthorized)

      group = create(:permission_group, account: account, permissions: ['view_reports'], report_keys: ['audit'])
      agent.account_users.first.update!(permission_group: group)
      get "#{url}/#{run.id}", headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['summary']).to include('average' => 95.0, 'audited' => 1)
      expect(response.parsed_body['items'].first).to include('score' => 95.0, 'classification' => 'Excelente', 'flagged' => [])
    end

    it 'answers not found when the plan does not include the audit' do
      account.disable_features!(:quality_audit)

      get "#{url}/#{run.id}", headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end
end
