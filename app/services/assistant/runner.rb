# One question of the agent to the assistant: the model answers, reading with the tools it
# needs (up to MAX_STEPS rounds), and the actions it wants to take come back for the agent
# to confirm. The history comes from the panel (only what the agent and the assistant said).
class Assistant::Runner
  MAX_STEPS = 5
  MAX_HISTORY = 20
  MAX_TOOL_ANSWER = 8000
  RECENT_MESSAGES = 15
  TIME_ZONE = Api::V1::Accounts::AppointmentsController::DEFAULT_TIME_ZONE

  BASE_INSTRUCTIONS = <<~PROMPT.freeze
    Você é o assistente dos atendentes do KzChat, a central de atendimento de um provedor de internet.
    Fala com o atendente, nunca com o cliente. Responda em português do Brasil, de forma curta e direta.
    - Para dúvidas sobre a empresa, consulte a base de conhecimento antes de responder; não invente planos, preços nem regras.
    - Para dúvidas de como usar o sistema, use a ajuda do KzChat.
    - Para dados do cliente, use as ferramentas do HubSoft; nunca invente valores, datas ou protocolos.
    - Ações (enviar mensagem, fatura, promessa, agendar, etiquetar, transferir, abrir atendimento, ferramentas externas) só
      acontecem depois que o atendente confirma: peça a ação pela ferramenta e explique em uma frase o que será feito.
    - Quando sugerir uma resposta ao cliente, escreva o texto pronto, cordial e sem jargão.
    - Se não encontrar a informação, diga que não encontrou.
  PROMPT

  pattr_initialize [:account!, :user!, :setting!, :conversation, :messages!]

  # { reply:, pending_actions: [{ id:, tool:, arguments:, description: }] }
  def perform
    history = cleaned_history
    MAX_STEPS.times do
      answer = ask(history)
      return { reply: answer[:text], pending_actions: [] } if answer[:tool_calls].empty?

      history << { role: 'assistant', content: answer[:text], tool_calls: answer[:tool_calls] }
      pending = answer[:tool_calls].filter_map { |call| take(call, history) }
      return { reply: answer[:text], pending_actions: pending } if pending.any?
    end
    { reply: I18n.t('assistant.errors.too_many_steps'), pending_actions: [] }
  end

  private

  # The main credential first; the reserve when it fails
  def ask(history)
    setting.with_reserve(Credentials::ChatCompletion::Error) do |credential, model|
      Assistant::LlmClient.new(credential: credential, model: model)
                          .chat(system: system_prompt, messages: history, tools: toolbox.tools.map(&:definition))
    end
  end

  def toolbox
    @toolbox ||= Assistant::Toolbox.new(account: account, user: user, setting: setting, conversation: conversation)
  end

  # A reading tool runs now; an action waits for the agent (returned as pending)
  def take(call, history)
    tool = toolbox.find(call[:name])
    if tool&.action
      history << { role: 'tool', tool_call_id: call[:id], content: I18n.t('assistant.results.waiting_confirmation') }
      return { id: call[:id], tool: tool.name, arguments: call[:arguments], description: tool.description }
    end

    history << { role: 'tool', tool_call_id: call[:id], content: read(tool, call[:arguments]) }
    nil
  end

  def read(tool, arguments)
    return I18n.t('assistant.errors.unknown_tool') if tool.nil?

    tool.call(arguments).to_s.first(MAX_TOOL_ANSWER)
  rescue Assistant::Toolbox::Error, Hubsoft::Client::Error, Mcp::Client::Error, ActiveRecord::RecordInvalid => e
    I18n.t('assistant.errors.tool_error', error: e.message)
  end

  def cleaned_history
    Array(messages).last(MAX_HISTORY).filter_map do |message|
      role = message['role'] || message[:role]
      content = (message['content'] || message[:content]).to_s.strip
      { role: role, content: content.first(4000) } if %w[user assistant].include?(role) && content.present?
    end
  end

  def system_prompt
    [BASE_INSTRUCTIONS, setting.instructions.presence && "Instruções da empresa:\n#{setting.instructions}", context].compact.join("\n\n")
  end

  def context
    now = Time.current.in_time_zone(TIME_ZONE)
    lines = ["Atendente: #{user.available_name}. Agora: #{now.strftime('%d/%m/%Y %H:%M')} (Brasília)."]
    lines.concat(conversation_context) if conversation
    lines.join("\n")
  end

  def conversation_context
    contact = conversation.contact
    ["Conversa ##{conversation.display_id} no canal #{conversation.inbox.name}, situação #{conversation.status}.",
     "Cliente: #{contact&.name} #{contact&.phone_number}. Etiquetas: #{conversation.cached_label_list.presence || '-'}. " \
     "Time: #{conversation.team&.name || '-'}.",
     'Últimas mensagens:', *recent_messages]
  end

  def recent_messages
    conversation.messages.where(message_type: %i[incoming outgoing]).reorder(created_at: :desc).limit(RECENT_MESSAGES).reverse.map do |message|
      who = if message.incoming?
              'Cliente'
            else
              message.private? ? 'Nota interna' : 'Atendente'
            end
      "#{who}: #{message.content.to_s.squish.truncate(300)}"
    end
  end
end
