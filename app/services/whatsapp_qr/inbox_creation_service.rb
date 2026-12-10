# Creates an unofficial WhatsApp inbox: an API inbox in Chatwoot plus its instance on the
# chosen engine. The QR code is read afterwards.
class WhatsappQr::InboxCreationService
  pattr_initialize [:account!, :name!, :provider!]

  def perform
    ActiveRecord::Base.transaction do
      inbox = account.inboxes.create!(name: name, channel: Channel::Api.create!(account: account))
      connection = inbox.create_whatsapp_qr_connection!(account: account, provider: provider)
      connection.update!(instance_id: connection.client.create_instance)
      inbox
    end
  end
end
