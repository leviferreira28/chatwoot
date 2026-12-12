require 'rails_helper'

RSpec.describe 'Account appearance API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/appearance" }
  let(:logo) { fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png') }

  it 'returns empty values before anything is customized' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('app_name' => nil, 'primary_color' => nil, 'logo_url' => nil)
  end

  it 'lets administrators set the name, colors and logo of their account only' do
    patch url, params: { app_name: 'KzNet', primary_color: '#1F7A4D', sidebar_background: '#0B2E1F', logo: logo },
               headers: admin.create_new_auth_token

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('app_name' => 'KzNet', 'primary_color' => '#1F7A4D', 'sidebar_background' => '#0B2E1F')
    expect(response.parsed_body['logo_url']).to start_with('/rails/active_storage/blobs/proxy/')
    expect(create(:account).appearance).to be_nil
  end

  it 'removes an image' do
    account.create_appearance!.logo.attach(logo)

    patch url, params: { remove_logo: true }, headers: admin.create_new_auth_token, as: :json

    expect(account.appearance.reload.logo).not_to be_attached
  end

  it 'rejects invalid colors' do
    patch url, params: { primary_color: 'green' }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'does not let agents change it' do
    patch url, params: { app_name: 'Outro' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
