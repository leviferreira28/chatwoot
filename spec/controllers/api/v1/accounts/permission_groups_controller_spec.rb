require 'rails_helper'

RSpec.describe 'Permission groups API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/permission_groups" }
  let(:account_user) { account.account_users.find_by(user: agent) }

  it 'lets an administrator create a group with its members' do
    post url, params: { name: 'Supervisor', permissions: %w[view_audit monitor_team], user_ids: [agent.id] },
              headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('name' => 'Supervisor', 'user_ids' => [agent.id])
    expect(account_user.reload.permission_group.permissions).to eq(%w[view_audit monitor_team])
  end

  it 'rejects an unknown permission and keeps agents out of it' do
    post url, params: { name: 'Errado', permissions: %w[delete_everything] }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post url, params: { name: 'Supervisor' }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'opens the audit to a group with "Ver auditoria"' do
    audit_url = "/api/v1/accounts/#{account.id}/audit_entries"
    get audit_url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)

    account_user.update!(permission_group: create(:permission_group, account: account, permissions: %w[view_audit]))
    get audit_url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
  end

  it 'keeps a group without "Devolver" from returning conversations to the queue' do
    inbox = create(:inbox, account: account)
    create(:inbox_member, user: agent, inbox: inbox)
    conversation = create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open)
    account_user.update!(permission_group: create(:permission_group, account: account, permissions: []))

    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/queue_return",
         params: { reason: 'Outro setor' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:forbidden)
    expect(conversation.reload.assignee).to eq(agent)
  end

  it 'lists the permissions in the user payload for the route guards' do
    account_user.update!(permission_group: create(:permission_group, account: account, permissions: %w[view_audit]))

    get '/api/v1/profile', headers: agent.create_new_auth_token, as: :json

    permissions = response.parsed_body['accounts'].find { |item| item['id'] == account.id }['permissions']
    expect(permissions).to include('agent', 'kz_view_audit')
    expect(permissions).not_to include('kz_return_to_queue')
  end

  it 'opens only the reports the group lists' do
    returns_url = "/api/v1/accounts/#{account.id}/conversation_returns"
    get returns_url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)

    group = create(:permission_group, account: account, permissions: %w[view_reports], report_keys: %w[returns])
    account_user.update!(permission_group: group)
    get returns_url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)

    get "/api/v1/accounts/#{account.id}/call_logs", headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'saves the reports of a group' do
    post url, params: { name: 'Gestão', permissions: %w[view_reports], report_keys: %w[overview agents] },
              headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('report_keys' => %w[overview agents])
    expect(account_user.reload.kz_report_allowed?('overview')).to be(false)
  end
end
