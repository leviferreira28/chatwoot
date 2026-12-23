# "Arquivar caixa" (inbox settings, administrators): the inbox leaves use and the lists but its
# conversations, messages and reports stay, as in search, the contact's history and reports.
# It is inactivated (a WhatsApp QR session paused keeping its keys, Inboxes::ActivationService),
# loses its AI agent and, as a hybrid transport, the official inbox goes back to sending on its
# own. Restoring takes it back to the lists still inactive, for "Reativar canal".
class Inboxes::ArchiveService
  pattr_initialize [:inbox!, :archived!]

  def perform
    archived ? archive : restore
    inbox
  end

  private

  def archive
    Inboxes::ActivationService.new(inbox: inbox, active: false).perform
    inbox.ai_agent_inbox&.destroy!
    inbox.hybrid_whatsapp_channels.each { |channel| channel.update!(hybrid_transport_inbox_id: nil) }
    inbox.update!(archived_at: inbox.archived_at || Time.current)
  end

  def restore
    inbox.update!(archived_at: nil)
  end
end
