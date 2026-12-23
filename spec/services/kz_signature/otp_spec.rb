require 'rails_helper'

RSpec.describe KzSignature::Otp do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:request) { kz_signature_request(conversation) }
  let(:otp) { described_class.new(request) }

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

    otp.verify!(sent_code)
    expect(request.reload.otp_verified_at).to be_present
    expect(request.otp_done?).to be(true)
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
end
