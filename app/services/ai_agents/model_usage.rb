# "Uso do modelo reserva" (Agentes de IA): how the agents' answers of a period went, from the
# conversations' AI logs. An answer is "reserva" when another model failed before the one that
# answered, and "falha" when every model failed and the conversation went to the team. A
# failure retried on the same model (rate limit, a timeout) that then answered is not reserva.
class AiAgents::ModelUsage
  PERIODS = { 'today' => 0, '7' => 6, '30' => 29 }.freeze
  MAX_ITEMS = 100
  # Answers with a failure read to list and group them
  MAX_READ = 2000

  pattr_initialize [:account!, :period!, { agent_name: nil }]

  def perform
    { agents: agents, items: items.first(MAX_ITEMS), groups: groups }
  end

  private

  def since
    Time.current.in_time_zone(QualityAudit::Period::TIME_ZONE).beginning_of_day - PERIODS.fetch(period).days
  end

  def logs
    scope = ConversationAiLog.where(account: account, kind: %w[step error], created_at: since..)
    agent_name.present? ? scope.where(detail('agente').eq(agent_name)) : scope
  end

  def detail(key)
    Arel::Nodes::InfixOperation.new('->>', ConversationAiLog.arel_table[:details], Arel::Nodes.build_quoted(key))
  end

  def with_detail(key)
    Arel::Nodes::InfixOperation.new('?', ConversationAiLog.arel_table[:details], Arel::Nodes.build_quoted(key))
  end

  # One row per agent: its answers, how many by a reserve model and how many failed
  def agents
    logs.group(detail('agente')).count.map do |name, total|
      own = items.select { |item| item[:agent] == name }
      { name: name, total: total, reserve: own.count { |item| item[:kind] == 'reserve' },
        failed: own.count { |item| item[:kind] == 'failed' } }
    end
  end

  def items
    @items ||= troubled.filter_map { |log| log.kind == 'error' ? failed_item(log) : reserve_item(log) }
  end

  # The answers with a failure: a step with falhas, or an error
  def troubled
    logs.where(kind: 'error').or(logs.where(with_detail('falhas')))
        .includes(:conversation).order(created_at: :desc).limit(MAX_READ)
  end

  def reserve_item(log)
    model = log.details['modelo']
    failures = Array(log.details['falhas']).map { |failure| split(failure) }.reject { |failure| failure[:model] == model }
    entry(log, 'reserve', model, failures) if failures.any?
  end

  def failed_item(log)
    entry(log, 'failed', nil, log.details['erro'].to_s.split(' | ').map { |failure| split(failure) })
  end

  def entry(log, kind, model, failures)
    { kind: kind, at: log.created_at, agent: log.details['agente'], conversation_id: log.conversation&.display_id,
      model: model, failures: failures }
  end

  # "gpt-6-luna: 400: mensagem" => { model:, error: }
  def split(failure)
    model, error = failure.to_s.split(': ', 2)
    { model: model, error: error.to_s.truncate(200) }
  end

  # The same error of the same model, with how many times and when it last happened
  def groups
    failures = items.flat_map { |item| item[:failures].map { |failure| failure.merge(at: item[:at]) } }
    grouped = failures.group_by { |failure| [failure[:model], failure[:error]] }.map do |(model, error), list|
      { model: model, error: error, count: list.size, last_at: list.pluck(:at).max }
    end
    grouped.sort_by { |group| -group[:count] }
  end
end
