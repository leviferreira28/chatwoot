require 'rails_helper'

RSpec.describe KzSignature::AuditPage do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:setting) { ready_kz_signature(account) }

  it 'lists who signed and each step, escaping what the customer typed' do
    request = kz_signature_request(conversation, signer_name: 'Maria <b>Silva</b>', signed_at: Time.zone.parse('2026-12-23 21:00:00 UTC'),
                                                 answers: [{ 'variable' => '{{cpf_cnpj_cliente}}', 'value' => '52998224725' }],
                                                 events: [{ 'event' => 'otp_verified', 'at' => '2026-12-23T20:59:00Z', 'ip' => '177.1.2.3' },
                                                          { 'event' => 'signed', 'at' => '2026-12-23T21:00:00Z', 'typed_name' => 'Maria' }])

    html = described_class.new(request, setting).html

    expect(html).to include('Maria &lt;b&gt;Silva&lt;/b&gt;', '52998224725', '177.1.2.3', '23/12/2026 18:00:00 (UTC-03:00)', 'KZNET:123')
    expect(html).not_to include('<b>Silva</b>')
    expect(described_class.new(request, setting, timestamp: false).html).not_to include(I18n.t('kz_signature.audit.seal_text',
                                                                                              subject: 'KZNET:123', issuer: 'AC TESTE'))
  end
end
