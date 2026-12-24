require 'rails_helper'

RSpec.describe KzSignature::FinalizeJob do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:client) { instance_double(KzSignature::Client) }
  let!(:request) { kz_signature_request(conversation, status: 'signing', signed_at: Time.current) }

  before do
    ready_kz_signature(account)
    allow(KzSignature::Client).to receive(:new).and_return(client)
  end

  it 'seals the signed contract with the audit page and delivers it to the team and the customer' do
    allow(client).to receive(:finalize).and_return(['%PDF-1.4 sealed', 'f00d'])

    described_class.perform_now(request.id)

    report = hash_including(audit_html: a_string_including('Maria Silva'), note: a_string_including('MARIA SILVA'),
                            footer: a_string_including("KZS-#{request.id}"),
                            qr_url: a_string_including('/public/api/v1/kz_signature_checks/'))
    expect(client).to have_received(:finalize).with(hash_including(timestamp: true, report: report))
    expect(request.reload).to have_attributes(status: 'signed', signed_sha256: 'f00d')
    expect(request.verify_token).to be_present
    expect(request.signed_pdf.download).to eq('%PDF-1.4 sealed')
    note = conversation.messages.where(private: true).last
    expect(note.content).to include('Termo SCM', 'f00d')
    expect(note.attachments.size).to eq(1)
  end

  it 'tries again later and, after the timestamp tries, seals without it; marks it failed when that fails too' do
    allow(client).to receive(:finalize).and_raise(KzSignature::Client::Error, 'timestamp server down')

    expect { described_class.perform_now(request.id) }.to have_enqueued_job(described_class).with(request.id, 2)
    described_class.perform_now(request.id, described_class::TIMESTAMP_TRIES + 1)

    expect(client).to have_received(:finalize).with(hash_including(timestamp: false))
    expect(request.reload.status).to eq('failed')
    expect(conversation.messages.activity.last.content).to include('Termo SCM')
  end
end
