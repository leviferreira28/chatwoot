require 'rails_helper'

RSpec.describe KzSignature::AuditPage do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:setting) { ready_kz_signature(account) }
  let(:request) do
    kz_signature_request(conversation, signer_name: 'Maria <b>Silva</b>', signed_at: Time.zone.parse('2026-12-23 21:00:00 UTC'),
                                       otp_verified_at: Time.current,
                                       answers: [{ 'variable' => '{{cpf_cnpj_cliente}}', 'value' => '52998224725' }],
                                       events: [{ 'event' => 'created', 'at' => '2026-12-23T20:58:00Z', 'by' => 'Levi' },
                                                { 'event' => 'otp_verified', 'at' => '2026-12-23T20:59:00Z', 'ip' => '177.1.2.3' },
                                                { 'event' => 'signed', 'at' => '2026-12-23T21:00:00Z', 'ip' => '177.1.2.3', 'typed_name' => 'Maria',
                                                  'location' => { 'latitude' => -11.66479, 'longitude' => -38.99491, 'accuracy' => 20 } }])
  end

  it 'shows the document, the QR Code with its access code, the signer card and the history, escaping what was typed' do
    html = described_class.new(request, setting).html

    expect(html).to include('Maria &lt;b&gt;Silva&lt;/b&gt;', 'MARIA &lt;B&gt;SILVA&lt;/B&gt;', '52998224725', 'KZNET:123', 'KZS-')
    expect(html).to include('src="kzsign:qr"', 'src="kzsign:logo"', request.access_code)
    expect(html).to include('177.1.2.3', '-11.66479, -38.99491', '23/12/2026 18:00:00', I18n.t('kz_signature.audit.by', name: 'Levi'),
                            '+5575999990000')
    expect(html).not_to include('<b>Silva</b>')
  end

  it 'leaves the timestamp out of the seal text when sealed without it' do
    seal_with_timestamp = I18n.t('kz_signature.audit.seal_text', subject: 'KZNET:123', issuer: 'AC TESTE')

    expect(described_class.new(request, setting).html).to include(ERB::Util.h(seal_with_timestamp))
    expect(described_class.new(request, setting, timestamp: false).html).not_to include(ERB::Util.h(seal_with_timestamp))
  end

  it 'shows the marked verification photos under Anexos and ends with the integrity lines' do
    photos = { 'selfie' => { image: 'marked-selfie', at: ActiveSupport::TimeZone['America/Bahia'].parse('2026-12-24 13:40:14') } }

    html = described_class.new(request, setting, photos: photos).html

    expect(html).to include(I18n.t('kz_signature.audit.attachments'), "data:image/jpeg;base64,#{Base64.strict_encode64('marked-selfie')}",
                            '24/12/2026 13:40:14', I18n.t('kz_signature.audit.integrity'))
  end
end
