# "Ferramentas › Execuções": the tools' calls of a period, to look into errors. Filters by
# tool, status and agent, and finds the calls of one attendance by its number (#) or its
# protocol. Gives a page of calls, each tool's calls and failures, and the same failure message
# of the same tool grouped. A call that is not "success" (refused, failed, blocked) counts as
# a failure.
class AgentTools::RunsReport
  PERIODS = { 'today' => 0, '7' => 6, '30' => 29 }.freeze
  PER_PAGE = 25
  # Failed calls read to group their messages
  MAX_GROUPED = 2000

  pattr_initialize [:account!, :period!, { tools: [], status: nil, agent: nil, search: nil, page: 1 }]

  def perform
    { payload: page_runs, meta: { count: runs.count, page: page, per_page: PER_PAGE }, summary: summary, groups: groups }
  end

  private

  def since
    Time.current.in_time_zone(QualityAudit::Period::TIME_ZONE).beginning_of_day - PERIODS.fetch(period).days
  end

  # The period, the tools and the attendance searched: what the summary counts
  def scope
    @scope ||= begin
      records = account.agent_tool_runs.where(created_at: since..)
      records = records.where(tool: tools) if tools.any?
      search.present? ? records.where(conversation_id: searched_conversations) : records
    end
  end

  def runs
    @runs ||= begin
      records = status.present? ? scope.where(status: status) : scope
      agent.present? ? records.where(agent: agent) : records
    end
  end

  def page_runs
    runs.includes(:conversation).order(created_at: :desc).offset((page - 1) * PER_PAGE).limit(PER_PAGE)
  end

  # "#123" or "123" is the attendance number; a protocol is the one saved on the conversation
  # or the date with the number (2026122500000123)
  def searched_conversations
    term = search.to_s.delete('#').strip
    conversations = account.conversations
    protocol = Arel::Nodes::InfixOperation.new('->>', Conversation.arel_table[:custom_attributes],
                                               Arel::Nodes.build_quoted(ConversationTools::Protocol::ATTRIBUTE))
    ids = conversations.where(protocol.eq(term)).ids
    ids += conversations.where(display_id: display_id_of(term)).ids if display_id_of(term)
    ids
  end

  def display_id_of(term)
    return unless term.match?(/\A\d+\z/)
    return term.to_i if term.length <= ConversationTools::Protocol::ID_DIGITS

    term.last(ConversationTools::Protocol::ID_DIGITS).to_i
  end

  def summary
    totals = scope.group(:tool).count
    failures = scope.where.not(status: 'success').group(:tool).count
    totals.map { |tool, total| { tool: tool, total: total, failures: failures[tool].to_i } }.sort_by { |row| -row[:failures] }
  end

  def groups
    failed = scope.where.not(status: 'success').order(created_at: :desc).limit(MAX_GROUPED).pluck(:tool, :status, :message, :created_at)
    grouped = failed.group_by { |tool, status, message, _at| [tool, status, message.to_s.truncate(200)] }.map do |(tool, status, message), list|
      { tool: tool, status: status, message: message, count: list.size, last_at: list.map(&:last).max }
    end
    grouped.sort_by { |group| -group[:count] }.first(20)
  end
end
