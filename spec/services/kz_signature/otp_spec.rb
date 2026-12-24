require 'rails_helper'

RSpec.describe KzSignature::Otp do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:request) { kz_signature_request(conversation) }
  let(:otp) { described_class.new(request, 'whatsapp') }

  before do
    allow(request).to receive(:conversation).and_return(conversation)
    allow(conversation).to receive(:can_reply?).and_return(true)
  end

  def sent_code
    conversation.messages.outgoing.last.content[/\*(\d{6})\*/, 1]
  end

  it 'sends the code in the conversation, keeps only its digest and hides the message later' do
    expect { otp.deliver! }.to have_enqueued_job(KzSignature::OtpRedactJob)

    expect(sent_code).to match(/\A\d{6}\z/)
    expect(request.reload.otp_digest).not_to include(sent_code)
    expect(request.otp_sends).to eq(1)
  end

  it 'confirms the WhatsApp code, which is all a default contract asks for' do
    otp.deliver!
    otp.verify!(sent_code)

    expect(request.reload.otp_verified_at).to be_present
    expect(request.code_done?('whatsapp')).to be(true)
    expect(request.codes_done?).to be(true)
    expect(request.events.pluck('event')).to eq(%w[otp_sent otp_verified])
  end

  it 'waits a minute between codes and stops at the limit' do
    otp.deliver!
    expect { otp.deliver! }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:wait) }

    request.update!(otp_sent_at: 2.minutes.ago, otp_sends: KzSignatureRequest::MAX_OTP_SENDS)
    expect { otp.deliver! }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:limit) }
  end

  it 'asks the customer to write first when the WhatsApp window is closed' do
    allow(conversation).to receive(:can_reply?).and_return(false)

    expect { otp.deliver! }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:window) }
    expect(conversation.messages.outgoing).to be_empty
  end

  it 'refuses a wrong code, then too many tries, and an old code' do
    otp.deliver!
    wrong = sent_code == '000000' ? '111111' : '000000'
    expect { otp.verify!(wrong) }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:wrong) }

    request.update!(otp_attempts: KzSignatureRequest::MAX_OTP_ATTEMPTS)
    expect { otp.verify!(sent_code) }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:attempts) }

    request.update!(otp_attempts: 0, otp_sent_at: 11.minutes.ago)
    expect { otp.verify!(sent_code) }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:expired) }
    expect(request.reload.otp_verified_at).to be_nil
  end

  context 'with the code by e-mail' do
    let(:email_otp) { described_class.new(request, 'email') }

    before { request.update!(options: { 'whatsapp_code' => true, 'email_code' => true }, signer_email: 'maria@example.com') }

    it 'mails the code with its own state and asks for both codes before signing' do
      code = nil
      delivery = instance_double(ActionMailer::MessageDelivery, deliver_now: true)
      allow(KzSignatureMailer).to receive(:with).and_return(KzSignatureMailer)
      allow(KzSignatureMailer).to receive(:otp_code) do |_contract, sent|
        code = sent
        delivery
      end

      email_otp.deliver!
      expect(delivery).to have_received(:deliver_now)
      expect(request.reload).to have_attributes(email_otp_sends: 1, otp_sends: 0)

      email_otp.verify!(code)
      expect(request.reload.code_done?('email')).to be(true)
      expect(request.codes_done?).to be(false)
      expect(request.events.pluck('event')).to eq(%w[email_otp_sent email_otp_verified])
    end

    it 'writes the e-mail with the code to the contact' do
      with_modified_env('SMTP_ADDRESS' => 'smtp.example.com') do
        mail = KzSignatureMailer.with(account: account).otp_code(request, '123456').message

        expect(mail.to).to eq(['maria@example.com'])
        expect(mail.subject).to include('123456')
        expect(mail.body.decoded).to include('123456', 'Termo SCM')
      end
    end

    it 'says when there is no e-mail or no mail server' do
      with_modified_env('SMTP_ADDRESS' => nil) do
        expect { email_otp.deliver! }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:email_unavailable) }
      end

      request.update!(signer_email: nil)
      expect { email_otp.deliver! }.to raise_error(described_class::Error) { |error| expect(error.code).to eq(:no_email) }
    end
  end
end
