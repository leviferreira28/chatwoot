# The description an agent registers in HubSoft (close dialog and Suporte tab): written by
# the AI of "Assistente" (Settings › IA, with its reserve) from the whole conversation, its
# notes included, in sections: the customer's report, what the AI agent did, what the agent
# did, the solution and what is pending. No CPF, passwords or card data.
class Hubsoft::TicketSummary
  FEATURE = 'copilot'.freeze
  MESSAGE_LIMIT = 120
  MAX_TEXT = 600

  SYSTEM = <<~PROMPT.freeze
    Você escreve a descrição do registro de um atendimento no sistema HubSoft da KzNet, provedor de
    internet, a partir da conversa inteira. Leia tudo: as mensagens do cliente, as do agente de IA, as do
    atendente e as notas internas. Responda em português do Brasil, em texto simples (sem markdown, sem
    asteriscos), exatamente nestas seções, cada uma começando numa linha nova:
    Relato do cliente: o que o cliente pediu ou relatou.
    Atendimento da IA: o que o agente de IA verificou e fez. Omita a seção se a IA não participou.
    Atendimento do atendente: o que o atendente verificou, orientou e fez. Omita a seção se nenhum atendente participou.
    Solução: como terminou (resolvido e como, pendente, encaminhado e para onde).
    Pendências: o que ainda falta fazer. Omita a seção se não houver.
    Uma ou duas frases objetivas por seção, só com o que está na conversa, sem saudações, sem inventar e
    sem CPF, senhas, códigos PIX ou dados de cartão. Responda só com a descrição.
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
