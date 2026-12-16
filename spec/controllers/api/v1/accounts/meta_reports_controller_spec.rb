require 'rails_helper'

RSpec.describe 'Meta report API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:official) do
    create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
  end
  let(:conversation) { create(:conversation, account: account, inbox: official.inbox) }
  let(:url) { "/api/v1/accounts/#{account.id}/meta_report" }

  def outgoing(attributes = {})
    create(:message, { account: account, inbox: official.inbox, conversation: conversation, message_type: :outgoing }.merge(attributes))
  end

  it 'is refused to an agent without the report in a permission group' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'counts linked and official messages, the estimated cost and the saving' do
    2.times { outgoing(content_attributes: { 'hybrid_state' => 'sent' }) }
    outgoing
    outgoing(content_attributes: { 'hybrid_state' => 'official_fallback' })
    outgoing(additional_attributes: { 'template_params' => { 'name' => 'promo', 'category' => 'MARKETING' } })
    outgoing(status: :failed, content_attributes: { 'external_error' => '131026: Não entregue.' })
    outgoing(private: true)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    body = response.parsed_body
    expect(body['linked']).to eq(2)
    expect(body['official']).to eq('SERVICE' => 2, 'MARKETING' => 1)
    expect(body['failed']).to eq('total' => 1, 'undeliverable' => 1)
    expect(body['saving_usd']).to eq((2 * Whatsapp::MetaRates.for('SERVICE')).round(4))
    expect(body['cost_usd']).to eq(((2 * Whatsapp::MetaRates.for('SERVICE')) + Whatsapp::MetaRates.for('MARKETING')).round(4))
    expect(body['daily'].sum { |day| day['linked'] + day['official'] }).to eq(5)
  end

  it 'lets an agent see it when their group has the Meta report' do
    group = create(:permission_group, account: account, permissions: ['view_reports'], report_keys: ['meta'])
    agent.account_users.find_by(account: account).update!(permission_group: group)

    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
  end
end
