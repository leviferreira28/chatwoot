# Runs an AI agent's tool with its fixed rules: it must be on and its integration set up,
# and after N failed attempts in the same conversation it stops and asks for a hand-over.
# Every call is recorded (AgentToolRun) and, in a conversation, shows in its AI log.
class AgentTools::Runner
  INPUT_VALUE_LIMIT = 100

  pattr_initialize [:context!]

  def perform(name, arguments = {})
    tool_class = AgentTools::Registry.find(name)
    return blocked(name, arguments, 'unknown_tool') if tool_class.nil?
    return blocked(name, arguments, 'disabled') unless context.setting.enabled?(tool_class.tool_name)
    return blocked(name, arguments, 'not_configured') unless tool_class.available?(context.account)
    return blocked(name, arguments, 'attempts', acao: 'escalar') if attempts_exhausted?(name)

    execute(tool_class, arguments.to_h.stringify_keys)
  end

  private

  def execute(tool_class, arguments)
    started_at = Time.current
    tool = tool_class.new(context)
    result, status = outcome(tool, arguments)
    result['envios'] = tool.previews if context.simulate || context.conversation.nil?
    record(tool_class.tool_name, arguments, status, result['message'], started_at)
    result
  end

  def outcome(tool, arguments)
    [tool.perform(arguments), 'success']
  rescue AgentTools::Refusal => e
    [{ 'success' => false, 'message' => e.message, 'data' => e.data }, 'refused']
  rescue Hubsoft::Client::Error => e
    failure(tool.class.tool_name, e)
  end

  def failure(name, error)
    context.state.bump_counter!("falhas:#{name}")
    result = { 'success' => false, 'message' => I18n.t('agent_tools.errors.failed', error: error.message.truncate(200)), 'data' => {} }
    result['acao'] = 'escalar' if attempts_exhausted?(name)
    [result, 'failed']
  end

  def attempts_exhausted?(name)
    context.state.counter("falhas:#{name}") >= context.setting.number('tentativas_por_ferramenta')
  end

  def blocked(name, arguments, reason, extra = {})
    message = I18n.t("agent_tools.errors.#{reason}")
    record(name.to_s, arguments.to_h.stringify_keys, 'blocked', message, Time.current)
    { 'success' => false, 'message' => message, 'data' => {} }.merge(extra.stringify_keys)
  end

  def record(name, arguments, status, message, started_at)
    AgentToolRun.create!(account: context.account, conversation: context.conversation, user: context.user, agent: context.agent,
                         tool: name, status: status, simulated: context.simulate || false, input: logged_input(name, arguments),
                         message: message.to_s.truncate(AgentToolRun::MESSAGE_LIMIT), duration_ms: ((Time.current - started_at) * 1000).round)
    log_in_conversation(name, status, message)
  end

  def log_in_conversation(name, status, message)
    return if context.conversation.nil?

    ConversationAiLog.create!(account: context.account, conversation: context.conversation, kind: 'tool', title: name,
                              details: { 'status' => status, 'agent' => context.agent, 'message' => message.to_s.truncate(300) })
  end

  def logged_input(name, arguments)
    tool_class = AgentTools::Registry.find(name)
    return { 'campos' => arguments.to_h.keys.join(', ') } if tool_class && !tool_class::LOG_INPUT

    safe_input(arguments)
  end

  # Short values, and a CPF/CNPJ only with its last digits
  def safe_input(arguments)
    arguments.to_h.transform_values do |value|
      text = value.to_s
      text = "***#{text.gsub(/\D/, '').last(4)}" if text.gsub(/\D/, '').length.in?([11, 14])
      text.truncate(INPUT_VALUE_LIMIT)
    end
  end
end
