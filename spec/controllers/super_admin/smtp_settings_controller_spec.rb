require 'rails_helper'

RSpec.describe 'Super Admin SMTP settings', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:url) { '/super_admin/smtp_setting' }
  let(:smtp_params) do
    { smtp_setting: { address: 'smtp.example.com', port: 587, security: 'starttls', username: 'avisos@example.com',
                      password: 'app-password', sender_name: 'KzNet', sender_email: 'avisos@example.com' } }
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('smtp-setting-test-key-32-bytes!!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'needs a signed-in super admin' do
    get url

    expect(response).to redirect_to(new_super_admin_session_path)
  end

  context 'with a signed-in super admin' do
    before { sign_in(super_admin, scope: :super_admin) }

    it 'shows the form without the saved password' do
      SmtpSetting.create!(smtp_params[:smtp_setting])

      get url

      expect(response).to have_http_status(:success)
      expect(response.body).to include('smtp.example.com')
      expect(response.body).not_to include('app-password')
    end

    it 'saves the mail server' do
      patch url, params: smtp_params

      expect(response).to redirect_to(url)
      expect(SmtpSetting.first).to have_attributes(address: 'smtp.example.com', port: 587, password: 'app-password')
    end

    it 'keeps the saved password when the form sends it blank' do
      SmtpSetting.create!(smtp_params[:smtp_setting])

      patch url, params: { smtp_setting: { port: 465, security: 'ssl', password: '' } }

      expect(SmtpSetting.first).to have_attributes(port: 465, password: 'app-password')
    end

    it 'shows the validation errors' do
      patch url, params: { smtp_setting: { address: 'smtp.example.com', port: 587, sender_email: 'not-an-email' } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(SmtpSetting.count).to eq(0)
    end

    it 'reports the mail server error of a failed test' do
      SmtpSetting.create!(smtp_params[:smtp_setting])
      smtp_error = Net::SMTPAuthenticationError.new(Net::SMTP::Response.parse('535 bad credentials'))
      test_mail = instance_double(Mail::Message)
      allow(test_mail).to receive(:deliver).and_raise(smtp_error)
      allow(EmailDeliveryTestMailer).to receive(:delivery_test).and_return(instance_double(ActionMailer::MessageDelivery, message: test_mail))

      post "#{url}/test"

      expect(response).to redirect_to(url)
      expect(flash[:alert]).to include('535 bad credentials')
    end

    it 'sends system mail through the saved server and sender' do
      SmtpSetting.create!(smtp_params[:smtp_setting])

      mail = EmailDeliveryTestMailer.delivery_test('agente@example.com', 'Agente').message

      expect(mail.from).to eq(['avisos@example.com'])
      expect(mail.delivery_method.settings).to include(address: 'smtp.example.com', port: 587, user_name: 'avisos@example.com',
                                                       enable_starttls_auto: true, ssl: false)
    end
  end
end
