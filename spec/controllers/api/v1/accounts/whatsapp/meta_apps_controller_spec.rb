require 'rails_helper'

RSpec.describe 'WhatsApp Meta apps API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:url) { "/api/v1/accounts/#{account.id}/whatsapp/meta_apps" }

  it 'lists the installation app and the apps the Super Admin allowed, without secrets' do
    allowed = create(:meta_app, name: 'Reserva')
    allowed.accounts << account
    create(:meta_app, name: 'Outra empresa')
    create(:installation_config, name: 'WHATSAPP_APP_ID', value: '111')

    get url, headers: admin.create_new_auth_token, as: :json

    apps = response.parsed_body['payload']
    expect(apps.pluck('name')).to eq([I18n.t('whatsapp.meta_apps.installation'), 'Reserva'])
    expect(apps.last).to include('id' => allowed.id, 'app_id' => allowed.app_id, 'configuration_id' => 'config-1')
    expect(apps.last).not_to have_key('app_secret')
  end

  it 'exchanges the signup code with the chosen app credentials' do
    meta_app = create(:meta_app, app_id: '222', app_secret: 'segredo')
    exchange = stub_request(:get, %r{graph.facebook.com/.*/oauth/access_token})
               .with(query: hash_including(client_id: '222', client_secret: 'segredo', code: 'abc'))
               .to_return(status: 200, body: { access_token: 'token' }.to_json, headers: { 'Content-Type' => 'application/json' })

    expect(Whatsapp::TokenExchangeService.new('abc', meta_app: meta_app).perform).to eq('token')
    expect(exchange).to have_been_requested
  end

  it 'finds the app a channel was made with' do
    meta_app = create(:meta_app)
    channel = instance_double(Channel::Whatsapp, provider_config: { 'meta_app_id' => meta_app.id })

    expect(MetaApp.for_channel(channel)).to eq(meta_app)
  end
end
