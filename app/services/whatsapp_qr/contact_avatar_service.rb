# Brings a contact's WhatsApp profile picture through an unofficial (QR code) session:
# the inbox's own session or, for official inboxes (coexistence), any connected session of
# the account. Hidden pictures stay hidden; a contact is checked at most once a day.
class WhatsappQr::ContactAvatarService
  CHECKED_AT_KEY = 'whatsapp_avatar_checked_at'.freeze
  RETRY_AFTER = 1.day

  pattr_initialize [:contact!, :inbox]

  def self.recently_checked?(contact)
    checked_at = contact.additional_attributes.to_h[CHECKED_AT_KEY].to_i
    checked_at > RETRY_AFTER.ago.to_i
  end

  def perform
    return if contact.avatar.attached? || phone.blank? || self.class.recently_checked?(contact) || connection.nil?

    mark_checked
    url = connection.client.profile_picture_url(number: phone)
    attach(url) if url.present?
  rescue WhatsappQr::Error => e
    Rails.logger.info("[WhatsApp QR] profile picture of contact #{contact.id} unavailable: #{e.message}")
  end

  private

  def phone
    contact.phone_number.to_s.gsub(/\D/, '').presence
  end

  def connection
    @connection ||= own_connection || WhatsappQrConnection.where(account_id: contact.account_id, status: 'connected').order(:id).first
  end

  def own_connection
    candidate = inbox&.whatsapp_qr_connection
    candidate if candidate&.status == 'connected'
  end

  def mark_checked
    contact.update!(additional_attributes: contact.additional_attributes.to_h.merge(CHECKED_AT_KEY => Time.current.to_i))
  end

  # Evolution Go answers with the image itself as a data URL
  def attach(url)
    return Avatar::AvatarFromUrlJob.perform_later(contact, url) unless url.start_with?('data:')

    contact.avatar.attach(io: StringIO.new(Base64.decode64(url.split(',', 2).last)), filename: 'whatsapp.jpg', content_type: 'image/jpeg')
  end
end
