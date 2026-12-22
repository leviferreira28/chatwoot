# Asks the agent's AI for one turn, running the tools it calls (up to MAX_STEPS rounds), and
# returns its final text. A failing model hands the same turn to the next one of the agent's
# order (main, then each fallback); when every one fails it raises AllFailed. A passing failure
# (rate limit, the service down for a moment, a timeout) is tried again on the same model
# first, so a turn doesn't switch models for a hiccup.
#
# escalar() is the engine's own tool: it keeps the summary for the team and tells the model
# to answer with acao "escalar".
class AiAgents::ModelCall
  MAX_STEPS = 6
  MAX_TOOL_ANSWER = 8000
  SAME_MODEL_RETRIES = 2
  RETRY_PAUSE_SECONDS = 1
  # 429 and 5xx answers, and network errors (no HTTP status in the message)
  PASSING_FAILURE = /\A(429|5\d\d):|\A\D/
  ESCALATE_TOOL = {
    name: 'escalar',
    description: 'Passa o atendimento para a equipe humana. Chame antes de responder com acao "escalar". ' \
                 'Assunto de outro agente de IA da equipe não usa esta ferramenta: responda com acao "transferir".',
    parameters: {
      type: 'object',
      properties: {
        resumo: { type: 'string', description: 'O problema e o que já foi feito, em uma linha.' },
        relato: { type: 'string', description: 'O que o cliente relatou, com as palavras dele quando ajudar.' },
        feito: { type: 'string', description: 'O que já foi verificado ou tentado (ferramentas, testes, resultados).' },
        sugestao: { type: 'string', description: 'O que o atendente pode fazer a seguir.' }
      },
      required: ['resumo']
    }
  }.freeze
  # The extra fields of escalar(), each one a line of the note for the team
  ESCALATION_FIELDS = %w[relato feito sugestao].freeze

  class AllFailed < StandardError; end

  # For the turn's log: the tools called and the models that failed before the one that answered
  attr_reader :escalation_summary, :model_used, :tools_called, :failures

  pattr_initialize [:agent!, :conversation!, :system!, :messages!]

  def perform
    @tools_called = []
    @failures = []
    history = messages.dup
    MAX_STEPS.times do
      answer = ask(history)
      return answer[:text] if answer[:tool_calls].empty?

      history << { role: 'assistant', content: answer[:text], tool_calls: answer[:tool_calls], provider_items: answer[:provider_items] }
      answer[:tool_calls].each { |call| history << { role: 'tool', tool_call_id: call[:id], content: run(call) } }
    end
    raise AllFailed, 'too many tool rounds'
  end

  private

  # The same request to each model in order until one answers
  def ask(history)
    errors = []
    attempts.each do |credential, model|
      answer = ask_model(credential, model, history)
      @model_used = model
      return answer
    rescue Credentials::ChatCompletion::Error => e
      errors << "#{model}: #{e.message}"
      @failures << errors.last
    end
    raise AllFailed, errors.join(' | ').presence || 'no model'
  end

  def ask_model(credential, model, history, retries = SAME_MODEL_RETRIES)
    client = Assistant::LlmClient.new(credential: credential, model: model, reasoning_effort: agent.reasoning_effort,
                                      cache_key: "kzchat-agent-#{agent.id}", json_output: true)
    client.chat(system: system, messages: history, tools: tools)
  rescue Credentials::ChatCompletion::Error => e
    raise unless retries.positive? && e.message.match?(PASSING_FAILURE)

    @failures << "#{model}: #{e.message}"
    sleep(RETRY_PAUSE_SECONDS)
    ask_model(credential, model, history, retries - 1)
  end

  def attempts
    @attempts ||= agent.attempts
  end

  def tools
    @tools ||= agent_tools.map(&:definition) + [ESCALATE_TOOL]
  end

  def agent_tools
    agent.tools.filter_map { |name| AgentTools::Registry.find(name) }
  end

  def run(call)
    @tools_called << call[:name]
    return escalate(call[:arguments]) if call[:name] == 'escalar'
    return { success: false, message: 'Ferramenta não liberada para este agente.' }.to_json unless agent.tools.include?(call[:name])

    runner.perform(call[:name], call[:arguments]).to_json.first(MAX_TOOL_ANSWER)
  end

  def escalate(arguments)
    @escalation_summary = escalation_text(arguments.to_h)
    { success: true, message: 'Registrado. Responda com acao "escalar" e avise o cliente que um atendente vai continuar.' }.to_json
  end

  def escalation_text(arguments)
    lines = ESCALATION_FIELDS.filter_map do |field|
      value = arguments[field].to_s.strip
      "#{I18n.t("ai_agents.engine.escalation_fields.#{field}")}: #{value}" if value.present?
    end
    [arguments['resumo'].to_s.strip, *lines].compact_blank.join("\n")
  end

  def runner
    @runner ||= AgentTools::Runner.new(
      context: AgentTools::Context.new(account: conversation.account, conversation: conversation, agent: agent.name,
                                       agent_role: agent.role, simulate: false)
    )
  end
end
