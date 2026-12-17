require 'rails_helper'

RSpec.describe 'Super Admin support access', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:account) { create(:account) }
  let(:url) { "/super_admin/accounts/#{account.id}/support_access" }

  before do
    skip('Skipping since MFA is not configured in this environment') unless Chatwoot.encryption_configured?
    super_admin.enable_two_factor!
    super_admin.update!(otp_required_for_login: true)
    sign_in(super_admin, scope: :super_admin)
  end

  it 'enters the account for an hour as an administrator taking no conversations, after the two-factor code' do
    post url, params: { otp_code: super_admin.reload.current_otp }

    expect(response).to have_http_status(:see_other)
    expect(response.location).to include('/app/login', 'sso_auth_token=')
    account_user = account.account_users.find_by(user: super_admin)
    expect(account_user).to have_attributes(role: 'administrator', accepts_conversations: false, accepts_calls: false)
    expect(account_user.support_expires_at).to be_within(1.minute).of(1.hour.from_now)
  end

  it 'refuses a wrong code' do
    post url, params: { otp_code: '000000' }

    expect(response).to redirect_to("/super_admin/accounts/#{account.id}")
    expect(account.account_users.find_by(user: super_admin)).to be_nil
  end

  it 'keeps a Super Admin who is already a member as a regular member' do
    create(:account_user, account: account, user: super_admin, role: :agent)

    post url, params: { otp_code: super_admin.reload.current_otp }

    expect(account.account_users.find_by(user: super_admin)).to have_attributes(role: 'agent', support_expires_at: nil)
  end
end
