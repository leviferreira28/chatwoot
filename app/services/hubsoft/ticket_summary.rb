# The description an agent registers in HubSoft when closing a conversation: written by the
# AI of "Assistente" (Settings › IA, with its reserve) from the whole conversation, the AI
# agent's part and the agent's, its notes included. No CPF, passwords or card data.
class Hubsoft::TicketSummary
  FEATURE = 'copilot'.freeze
  MESSAGE_LIMIT = 120
  MAX_TEXT = 600

  SYSTEM = <<~PROMPT.freeze
    Você escreve a descrição do registro de um atendimento no sistema HubSoft da KzNet, provedor de
    internet. A partir da conversa, escreva em português do Brasil, em texto corrido de até 5 linhas:
    o que o cliente pediu ou relatou; o que foi verificado e feito, pelo agente de IA e pelo atendente;
    e como o atendimento terminou (resolvido, pendente, encaminhado). Seja objetivo, sem saudações,
    sem inventar nada que não esteja na conversa e sem CPF, senhas, códigos PIX ou dados de cartão.
    Responda só com a descrição.
  PROMPT

  class Error < StandardError; end

  pattr_initialize [:conversation!]

  def perform
    setting = conversation.account.ai_feature_settings.find_by(feature: FEATURE)
    raise Error, I18n.t('hubsoft.summary.not_linked') if setting&.credential.nil?

    setting.with_reserve(Credentials::ChatCompletion::Error) do |credential, model|
      Credentials::ChatCompletion.new(credential: credential, model: model, system: SYSTEM, prompt: transcript).perform
    end.to_s.strip
  rescue Credentials::ChatCompletion::Error => e
    raise Error, I18n.t('hubsoft.summary.failed', error: e.message.truncate(200))
  end

  private

  def transcript
    messages = conversation.messages.where(message_type: %i[incoming outgoing]).where.not(content: [nil, ''])
                           .reorder(id: :desc).limit(MESSAGE_LIMIT).includes(:sender).to_a.reverse
    messages.map { |message| "#{speaker(message)}: #{message.content.to_s.squish.first(MAX_TEXT)}" }.join("\n")
  end

  def speaker(message)
    return 'Cliente' if message.incoming?

    ai_agent = message.content_attributes['ai_agent']
    who = ai_agent ? "Agente de IA #{ai_agent['name']}" : "Atendente #{message.sender&.try(:available_name) || ''}".strip
    message.private? ? "Nota interna (#{who})" : who
  end
end
