# What ZapSign says about a contract sent from a conversation: once every signer signed, the
# signed PDF goes into the conversation as a private note; a refusal or a deletion is noted.
# Each signature before the last only updates the "Contratos" tab.
class Zapsign::WebhookJob < ApplicationJob
  queue_as :default
  # The payload has the customer's data (name, CPF, phone, the contract's answers)
  self.log_arguments = false

  DOWNLOAD_TIMEOUT = 30

  def perform(account_id, payload)
    record = ZapsignDocument.find_by(account_id: account_id, doc_token: payload['token'])
    return if record.nil?

    I18n.with_locale(record.account.locale) { handle(record, payload) }
  end

  private

  # The notes go in the account's language
  def handle(record, payload)
    case payload['event_type']
    when 'doc_signed' then signed(record, payload)
    when 'doc_refused' then finish(record, 'refused')
    when 'doc_deleted' then finish(record, 'deleted')
    end
  end

  def signed(record, payload)
    record.update!(updated_at: Time.current)
    return unless payload['status'] == 'signed' && record.status == 'pending'

    record.update!(status: 'signed', signed_at: Time.current)
    attach_signed_file(record, payload['signed_file'])
    Contracts::SignedNotifier.new(record.conversation, record.name, nil).perform
  end

  def finish(record, status)
    return unless record.status == 'pending'

    record.update!(status: status)
    activity(record, I18n.t("zapsign.notes.#{status}", contract: record.name))
  end

  # The link lasts 60 minutes: the file is kept in the conversation
  def attach_signed_file(record, url)
    note = record.conversation.messages.new(account: record.account, inbox: record.conversation.inbox, message_type: :outgoing,
                                            private: true, content: I18n.t('zapsign.notes.signed', contract: record.name))
    file = url.present? && download(url)
    attach(note, record, file) if file
    note.save!
  end

  def attach(note, record, file)
    note.attachments.new(account_id: record.account_id, file_type: :file,
                         file: { io: file, filename: "#{record.name.parameterize}-assinado.pdf", content_type: 'application/pdf' })
  end

  def download(url)
    response = HTTParty.get(url, timeout: DOWNLOAD_TIMEOUT)
    response.success? ? StringIO.new(response.body) : nil
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError
    nil
  end

  def activity(record, content)
    record.conversation.messages.create!(account: record.account, inbox: record.conversation.inbox, message_type: :activity, content: content)
  end
end
