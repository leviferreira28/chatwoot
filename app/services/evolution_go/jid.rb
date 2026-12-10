# WhatsApp addresses as Evolution Go sends them: "5575999990000@s.whatsapp.net", with a
# device suffix ("5575999990000:12@s.whatsapp.net") for the session's own number
module EvolutionGo::Jid
  PERSONAL_SUFFIX = '@s.whatsapp.net'.freeze

  def self.personal?(jid)
    jid.to_s.end_with?(PERSONAL_SUFFIX)
  end

  def self.phone(jid)
    return if jid.blank? || !personal?(jid)

    jid.to_s.split('@').first.split(':').first.presence
  end
end
