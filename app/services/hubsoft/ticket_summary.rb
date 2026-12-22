# The record an agent registers in HubSoft (close dialog, Suporte tab, description editor):
# written by the AI of "Assistente" (Settings › IA, with its reserve) from the whole
# conversation, its notes included. The opening (the customer's report) goes to the ticket's
# opening description; the closing (what the AI agent and the agent did, the solution, what is
# pending) to its closing description when it is registered finished. summary has both, for a
# ticket left open. The opening starts with the conversation's KzChat protocol when the text
# does not have it. No CPF, passwords or card data.
class Hubsoft::TicketSummary
  FEATURE = 'copilot'.freeze
  MESSAGE_LIMIT = 120
  MAX_TEXT = 600

  CLOSING_MARK = '=== FECHAMENTO ==='.freeze
  SYSTEM = <<~PROMPT.freeze
    Você escreve o registro de um atendimento no sistema HubSoft da KzNet, provedor de internet, a partir
    da conversa inteira. Leia tudo: as mensagens do cliente, as do agente de IA, as do atendente e as
    notas internas. Responda em português do Brasil, em texto simples (sem markdown, sem asteriscos), em
    duas partes, cada seção começando numa linha nova:
    Primeiro a abertura:
    Relato do cliente: o que o cliente pediu ou relatou.
    Depois uma linha só com #{CLOSING_MARK} e então o fechamento:
    Atendimento da IA: o que o agente de IA verificou e fez. Omita a seção se a IA não participou.
    Atendimento do atendente: o que o atendente verificou, orientou e fez. Omita a seção se nenhum atendente participou.
    Solução: como terminou (resolvido e como, pendente, encaminhado e para onde).
    Pendências: o que ainda falta fazer. Omita a seção se não houver.
    É para leitura rápida: uma frase curta e objetiva por seção (no máximo duas quando indispensável), sem
    detalhes repetidos, e o registro inteiro com até 600 caracteres. Só o que está na conversa, sem
    saudações, sem inventar e sem CPF, senhas, códigos PIX ou dados de cartão. Responda só com o registro.
  PROMPT

  class Error < StandardError; end

  pattr_initialize [:conversation!]

  # The KzChat protocol on top of the opening, unless the text already has it
  def self.with_protocol(conversation, text)
    protocol = ConversationTools::Protocol.for(conversation)
    return text if text.to_s.include?(protocol)

    [I18n.t('hubsoft.summary.protocol', protocol: protocol), text].compact_blank.join("\n")
  end

  def perform
    setting = conversation.account.ai_feature_settings.find_by(feature: FEATURE)
    raise Error, I18n.t('hubsoft.summary.not_linked') if setting&.credential.nil?

    split(written(setting))
  rescue Credentials::ChatCompletion::Error => e
    raise Error, I18n.t('hubsoft.summary.failed', error: e.message.truncate(200))
  end

  private

  def written(setting)
    setting.with_reserve(Credentials::ChatCompletion::Error) do |credential, model|
      Credentials::ChatCompletion.new(credential: credential, model: model, system: SYSTEM, prompt: transcript).perform
    end.to_s.strip
  end

  # { opening:, closing:, summary: } — without the mark, all of it is the opening
  def split(text)
    opening, closing = text.split(/^\s*=+\s*FECHAMENTO\s*=+\s*$/i, 2).map(&:strip)
    opening = self.class.with_protocol(conversation, opening)
    { opening: opening, closing: closing.to_s, summary: [opening, closing].compact_blank.join("\n") }
  end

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
