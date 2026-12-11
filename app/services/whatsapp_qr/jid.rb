# WhatsApp addresses as the engines send them: "5575999990000@s.whatsapp.net", with a
# device suffix ("5575999990000:12@s.whatsapp.net") for the session's own number
module WhatsappQr::Jid
  PERSONAL_SUFFIX = '@s.whatsapp.net'.freeze

  def self.phone(jid)
    return if jid.blank? || !jid.to_s.end_with?(PERSONAL_SUFFIX)

    jid.to_s.split('@').first.split(':').first.presence
  end

  # The first address of a 1:1 chat among the given ones (chats may come as a LID, with
  # the phone address in an "alt" field)
  def self.first_phone(*jids)
    jids.flatten.filter_map { |jid| phone(jid) }.first
  end

  def self.from_phone(number)
    "#{number.to_s.gsub(/\D/, '')}#{PERSONAL_SUFFIX}"
  end
end
