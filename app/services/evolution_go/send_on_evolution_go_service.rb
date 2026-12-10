# Outgoing messages of an unofficial WhatsApp inbox (an API inbox with an Evolution Go
# session). The number comes from the contact, since a conversation started in the
# dashboard has no phone as its source id.
class EvolutionGo::SendOnEvolutionGoService < Base::SendOnChannelService
  private

  def channel_class
    Channel::Api
  end

  def perform_reply
    phone = contact.phone_number.presence || contact_inbox.source_id
    message_id = EvolutionGo::MessageSender.new(connection: inbox.evolution_go_connection, phone: phone, message: message).perform
    message.update!(source_id: message_id) if message_id.present?
  rescue EvolutionGo::Client::Error => e
    message.update!(status: :failed, external_error: e.message)
  end
end
