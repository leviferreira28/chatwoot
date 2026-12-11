# Deleting a message keeps it for the team: it stays in the conversation crossed out, in
# the private note style, with who deleted it. On unofficial WhatsApp the agent's message
# is also deleted for the customer; a message the customer deletes there is marked too.
module MessageSoftDelete
  extend ActiveSupport::Concern

  def mark_deleted!(by: nil)
    attributes = content_attributes.merge(
      'deleted' => true, 'deleted_at' => Time.current.to_i,
      'deleted_by' => by.is_a?(User) ? by.available_name : 'contact'
    )
    update!(content_attributes: attributes)
    WhatsappQr::RevokeMessageJob.perform_later(id) if by.is_a?(User) && revocable_on_whatsapp_qr?
  end

  private

  def revocable_on_whatsapp_qr?
    !incoming? && source_id.present? && inbox.whatsapp_qr_connection.present?
  end
end
