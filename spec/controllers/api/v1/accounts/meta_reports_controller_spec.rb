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

  let(:meta_pricing) { %r{graph\.facebook\.com/v[\d.]+/123456789\?} }

  before { stub_request(:get, meta_pricing).to_return(status: 400, body: { error: { message: 'Sem permissão' } }.to_json, headers: json) }

  def json
    { 'Content-Type' => 'application/json' }
  end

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

  it "brings Meta's own volume and cost and prices the saving at what a service message really cost" do
    2.times { outgoing(content_attributes: { 'hybrid_state' => 'sent' }) }
    meta_answer = {
      currency: 'BRL',
      pricing_analytics: { data: [{ data_points: [
        { start: 1_765_843_200, end: 1_765_929_600, pricing_category: 'SERVICE', volume: 10, cost: 0.4 },
        { start: 1_765_843_200, end: 1_765_929_600, pricing_category: 'MARKETING', volume: 1, cost: 0.32 }
      ] }] }
    }
    stub_request(:get, meta_pricing).to_return(status: 200, body: meta_answer.to_json, headers: json)

    get url, headers: admin.create_new_auth_token, as: :json

    meta = response.parsed_body['meta']
    expect(meta['available']).to be(true)
    expect(meta['currency']).to eq('BRL')
    expect(meta['cost']).to eq(0.72)
    expect(meta['by_category']['SERVICE']).to eq('volume' => 10, 'cost' => 0.4)
    expect(meta['saving']).to eq(0.08)
  end

  it "keeps the KzChat count when Meta can't answer" do
    outgoing

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body['official']).to eq('SERVICE' => 1)
    expect(response.parsed_body['meta']).to include('available' => false, 'error' => 'Sem permissão')
  end
end
