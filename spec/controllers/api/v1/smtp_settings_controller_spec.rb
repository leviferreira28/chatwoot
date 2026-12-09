require 'rails_helper'

RSpec.describe 'SMTP settings API', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:admin) { create(:user, account: create(:account), role: :administrator) }
  let(:url) { '/api/v1/smtp_setting' }
  let(:smtp_params) do
    { smtp_setting: { address: 'smtp.example.com', port: 587, security: 'starttls', username: 'avisos@example.com',
                      password: 'app-password', sender_name: 'KzNet', sender_email: 'avisos@example.com' } }
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('smtp-setting-test-key-32-bytes!!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'saves the mail server without ever returning the password' do
    patch url, params: smtp_params, headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('configured' => true, 'address' => 'smtp.example.com', 'password_saved' => true)
    expect(response.parsed_body).not_to have_key('password')
  end

  it 'keeps the saved password when the form sends it blank' do
    SmtpSetting.create!(smtp_params[:smtp_setting])

    patch url, params: { smtp_setting: { port: 465, security: 'ssl', password: '' } }, headers: super_admin.create_new_auth_token, as: :json

    expect(SmtpSetting.first).to have_attributes(port: 465, password: 'app-password')
  end

  it 'is only available to super admins' do
    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'reports the mail server error of a failed test' do
    SmtpSetting.create!(smtp_params[:smtp_setting])
    smtp_error = Net::SMTPAuthenticationError.new(Net::SMTP::Response.parse('535 bad credentials'))
    test_mail = instance_double(Mail::Message)
    allow(test_mail).to receive(:deliver).and_raise(smtp_error)
    allow(EmailDeliveryTestMailer).to receive(:delivery_test).and_return(instance_double(ActionMailer::MessageDelivery, message: test_mail))

    post "#{url}/test", headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to include('535 bad credentials')
  end

  it 'sends system mail through the saved server and sender' do
    SmtpSetting.create!(smtp_params[:smtp_setting])

    mail = EmailDeliveryTestMailer.delivery_test('agente@example.com', 'Agente').message

    expect(mail.from).to eq(['avisos@example.com'])
    expect(mail.delivery_method.settings).to include(address: 'smtp.example.com', port: 587, user_name: 'avisos@example.com',
                                                     enable_starttls_auto: true, ssl: false)
  end
end
