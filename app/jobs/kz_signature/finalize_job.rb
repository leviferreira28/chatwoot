# Seals a contract the customer just signed: kzsign joins the audit page and signs the PDF
# with the company's A1, timestamped. If the timestamp server or kzsign fails it tries again
# a few minutes later; after TIMESTAMP_TRIES it seals without the timestamp, and if that
# fails too the contract is marked failed for the team. The signed PDF goes to the
# conversation as a private note and to the customer.
class KzSignature::FinalizeJob < ApplicationJob
  queue_as :default
  TIMESTAMP_TRIES = 3

  def perform(request_id, attempt = 1)
    request = KzSignatureRequest.find_by(id: request_id)
    return unless request&.status == 'signing'

    I18n.with_locale(request.account.locale) { finalize(request, attempt) }
  end

  private

  def finalize(request, attempt)
    setting = KzSignatureSetting.for(request.account)
    timestamp = attempt <= TIMESTAMP_TRIES
    pdf, sha256 = KzSignature::Client.new.finalize(pdf: request.original_pdf.download, setting: setting, timestamp: timestamp,
                                                   audit_html: KzSignature::AuditPage.new(request, setting, timestamp: timestamp).html,
                                                   reason: I18n.t('kz_signature.seal_reason', name: request.signer_name))
    store(request, pdf, sha256, timestamp)
    KzSignature::Delivery.new(request, pdf).perform
  rescue KzSignature::Client::Error => e
    retry_or_fail(request, attempt, e)
  end

  def store(request, pdf, sha256, timestamp)
    request.signed_pdf.attach(io: StringIO.new(pdf), filename: "#{request.name.parameterize.presence || 'contrato'}-assinado.pdf",
                              content_type: 'application/pdf')
    request.update!(status: 'signed', signed_sha256: sha256)
    request.record_event!('sealed', nil, 'sha256' => sha256, 'timestamp' => timestamp)
  end

  def retry_or_fail(request, attempt, error)
    return self.class.set(wait: attempt.minutes).perform_later(request.id, attempt + 1) if attempt <= TIMESTAMP_TRIES

    request.update!(status: 'failed')
    request.record_event!('failed', nil, 'error' => error.message.truncate(200))
    request.conversation.messages.create!(account: request.account, inbox: request.conversation.inbox, message_type: :activity,
                                          content: I18n.t('kz_signature.notes.failed', contract: request.name))
  end
end
