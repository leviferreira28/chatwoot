require 'rails_helper'

RSpec.describe 'Audit of sign-ins', type: :request do
  let(:account) { create(:account) }
  let!(:user) { create(:user, password: 'Password1!', account: account) }

  it 'records a successful sign-in with the method and the browser' do
    post new_user_session_url, params: { email: user.email, password: 'Password1!' },
                               headers: { 'User-Agent' => 'Firefox' }, as: :json

    expect(AccessLog.last).to have_attributes(user_id: user.id, success: true, login_method: 'password', user_agent: 'Firefox')
  end

  it 'records a failed sign-in with the reason' do
    post new_user_session_url, params: { email: user.email, password: 'wrong' }, as: :json

    expect(AccessLog.last).to have_attributes(user_id: user.id, success: false, failure_reason: 'bad_credentials')
  end

  it "lists the account users' sign-ins to administrators only" do
    admin = create(:user, account: account, role: :administrator)
    agent = create(:user, account: account, role: :agent)
    AccessLog.create!(user: user, email: user.email, success: true, login_method: 'password')

    get "/api/v1/accounts/#{account.id}/access_logs", headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('email')).to eq([user.email])

    get "/api/v1/accounts/#{account.id}/access_logs", headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end
end
