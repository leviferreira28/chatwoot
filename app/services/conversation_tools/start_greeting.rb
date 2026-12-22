# The standard greeting ("Mensagens padrão") sent by the server when the agent starts a
# conversation that reached them ("Iniciar atendimento"), as their own reply: their name
# signature on top unless they turned it off for the channel, as the dashboard signs. It no
# longer depends on the reply box loading in time. Nothing without a greeting; out of the
# WhatsApp 24 h window it cannot go out (:window_closed) and the dashboard leaves it in the
# editor, except on a hybrid inbox, whose linked WhatsApp always sends.
class ConversationTools::StartGreeting
  pattr_initialize [:conversation!, :user!]

  def perform
    template = conversation.account.greeting_message
    return if template.blank?
    return :window_closed unless conversation.can_reply? || hybrid?

    text = ConversationTools::StandardMessageRenderer.new(conversation: conversation, user: user).render(template)
    Messages::MessageBuilder.new(user, conversation, { content: signed(text) }).perform
    :sent
  end

  private

  def hybrid?
    channel = conversation.inbox.channel
    channel.is_a?(Channel::Whatsapp) && channel.hybrid?
  end

  def signed(text)
    name = (user.display_name.presence || user.name).to_s.strip
    return text if name.blank? || !signature_on?

    "**#{name}:**\n#{text}"
  end

  # The dashboard's per-channel switch ("<channel>_signature_enabled"), on unless turned off
  def signature_on?
    slug = conversation.inbox.channel_type.to_s.downcase.sub(' ', '_').sub('-', '_').sub('::', '_')
    user.ui_settings.to_h["#{slug}_signature_enabled"] != false
  end
end
