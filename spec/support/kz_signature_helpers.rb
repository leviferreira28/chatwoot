# Setup shared by the KzSign specs: an account with the module, a certificate
# that kzsign accepted, a conversation with a WhatsApp contact and a contract to sign.
module KzSignatureHelpers
  def ready_kz_signature(account)
    account.enable_features!(:kz_signature)
    KzSignatureSetting.for(account).tap do |setting|
      setting.update!(certificate: Base64.strict_encode64('pfx'), certificate_password: 'senha', certificate_subject: 'KZNET:123',
                      certificate_issuer: 'AC TESTE', certificate_expires_at: 1.year.from_now)
    end
  end

  def kz_signature_request(conversation, attributes = {})
    request = KzSignatureRequest.new({ account: conversation.account, conversation: conversation, contact: conversation.contact,
                                       name: 'Termo SCM', signer_name: 'Maria Silva', signer_phone: '+5575999990000',
                                       options: { 'whatsapp_code' => true, 'location' => false }, original_sha256: 'abc',
                                       expires_at: 7.days.from_now }.merge(attributes))
    request.original_pdf.attach(io: StringIO.new('%PDF-1.4 original'), filename: 'termo.pdf', content_type: 'application/pdf')
    request.save!
    request
  end
end

RSpec.configure { |config| config.include KzSignatureHelpers }
