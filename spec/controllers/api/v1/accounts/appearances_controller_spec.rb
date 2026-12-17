require 'rails_helper'

RSpec.describe 'Account appearance API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  # KzNet support: a Super Admin who entered the account
  let(:support) do
    create(:super_admin).tap { |super_admin| create(:account_user, account: account, user: super_admin, role: :administrator) }
  end
  let(:url) { "/api/v1/accounts/#{account.id}/appearance" }
  let(:logo) { fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png') }

  it 'returns empty values before anything is customized' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('app_name' => nil, 'primary_color' => nil, 'logo_url' => nil)
  end

  it 'lets support set the name, colors and logo of the account only' do
    patch url, params: { app_name: 'KzNet', primary_color: '#1F7A4D', sidebar_background: '#0B2E1F', logo: logo },
               headers: support.create_new_auth_token

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('app_name' => 'KzNet', 'primary_color' => '#1F7A4D', 'sidebar_background' => '#0B2E1F')
    expect(response.parsed_body['logo_url']).to start_with('/rails/active_storage/blobs/proxy/')
    expect(create(:account).appearance).to be_nil
  end

  it 'removes an image' do
    account.create_appearance!.logo.attach(logo)

    patch url, params: { remove_logo: true }, headers: support.create_new_auth_token, as: :json

    expect(account.appearance.reload.logo).not_to be_attached
  end

  it 'keeps the dark mode color, the K-Zé color and the home page layout' do
    layout = {
      blocks: [{ key: 'announcement', visible: true }, { key: 'greeting', visible: true }, { key: 'tips', visible: false }],
      announcement: { enabled: true, title: 'Manutenção', text: 'Sábado às 23h', link_url: 'https://kznet.com.br' }
    }

    patch url, params: { primary_color_dark: '#36E05A', mascot_color: '#FFB020', home_layout: layout.to_json },
               headers: support.create_new_auth_token
    expect(response).to have_http_status(:unprocessable_entity)

    layout[:blocks].pop
    patch url, params: { primary_color_dark: '#36E05A', mascot_color: '#FFB020', home_layout: layout.to_json },
               headers: support.create_new_auth_token

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('primary_color_dark' => '#36E05A', 'mascot_color' => '#FFB020')
    expect(response.parsed_body['home_layout']['blocks'].pluck('key')).to eq(%w[announcement greeting])
  end

  it 'rejects an announcement link that is not a web address' do
    layout = { announcement: { enabled: true, title: 'Aviso', link_url: 'javascript:alert(1)' } }

    patch url, params: { home_layout: layout.to_json }, headers: support.create_new_auth_token

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'rejects invalid colors' do
    patch url, params: { primary_color: 'green' }, headers: support.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'does not let agents or the account administrators change it' do
    patch url, params: { app_name: 'Outro' }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)

    patch url, params: { app_name: 'Outro' }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end
end
