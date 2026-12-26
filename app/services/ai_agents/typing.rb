# The "digitando..." the customer sees on WhatsApp while the AI thinks and before each balloon
# of its reply. On the official API (also in hybrid mode, when the customer's last message came
# through it) it marks that message as read (WhatsApp shows it only with the blue ticks) and
# lasts until the reply or 25 s; a linked device's presence often does not show. Otherwise it is
# the unofficial session's presence (the inbox's own or the hybrid transport). Best effort:
# other channels, a disconnected session or a failure change nothing in the reply.
class AiAgents::Typing
  pattr_initialize [:conversation!]

  def show
    return official_typing if official? && official_message_id

    connection = qr_connection
    session_typing(connection) if connection&.status == 'connected'
  rescue StandardError => e
    Rails.logger.warn("[ai_agents] typing failed for conversation #{conversation.id}: #{e.class} #{e.message}")
  end

  private

  def inbox
    conversation.inbox
  end

  def qr_connection
    return inbox.whatsapp_qr_connection if inbox.whatsapp_qr_connection

    inbox.channel.hybrid_transport_inbox&.whatsapp_qr_connection if official?
  end

  def session_typing(connection)
    client = connection.client
    client.send_typing(number: conversation.contact_inbox.source_id.to_s.gsub(/\D/, '')) if client.respond_to?(:send_typing)
  end

  def official?
    inbox.channel.is_a?(Channel::Whatsapp) && inbox.channel.provider == 'whatsapp_cloud'
  end

  # WhatsApp needs the customer's last message for it, received through the official API
  def official_message_id
    @official_message_id ||= conversation.messages.incoming.where(private: false).reorder(id: :desc).pick(:source_id)
                                         .to_s.presence&.then { |id| id if id.start_with?('wamid.') }
  end

  def official_typing
    HTTParty.post(official_url, headers: inbox.channel.provider_service.api_headers, timeout: AiAgents::DeliveryJob::TYPING_ALLOWANCE,
                                body: { messaging_product: 'whatsapp', status: 'read', message_id: official_message_id,
                                        typing_indicator: { type: 'text' } }.to_json)
  end

  def official_url
    base = ENV.fetch('WHATSAPP_CLOUD_BASE_URL', 'https://graph.facebook.com')
    "#{base}/v24.0/#{inbox.channel.provider_config['phone_number_id']}/messages"
  end
end
