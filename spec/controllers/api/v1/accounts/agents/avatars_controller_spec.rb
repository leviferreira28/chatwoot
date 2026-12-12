require 'rails_helper'

RSpec.describe 'Agent avatar API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/agents/#{agent.id}/avatar" }
  let(:avatar) { fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png') }

  it 'lets an administrator set and remove the photo of an agent' do
    put url, params: { avatar: avatar }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:ok)
    expect(agent.reload.avatar).to be_attached
    expect(response.parsed_body['thumbnail']).to be_present

    delete url, headers: admin.create_new_auth_token

    expect(agent.reload.avatar).not_to be_attached
  end

  it 'does not let an agent change the photo of a colleague' do
    put url, params: { avatar: avatar }, headers: create(:user, account: account, role: :agent).create_new_auth_token

    expect(response).to have_http_status(:unauthorized)
    expect(agent.reload.avatar).not_to be_attached
  end

  it 'only finds agents of the account' do
    other = create(:user)
    put "/api/v1/accounts/#{account.id}/agents/#{other.id}/avatar", params: { avatar: avatar }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:not_found)
  end
end
