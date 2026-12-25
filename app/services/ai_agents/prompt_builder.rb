# Builds the prompt an AI agent receives: the system block every agent shares (identity, the
# other agents, the answer format, the common rules, the reasons of service and the context
# of the conversation), then its own prompt and internal base, then the knowledge base items
# its role always reads. When the agent's prompt has {{agentes_disponiveis}}, the list of the
# other agents goes there instead of in the system block. The context variables
# ({{protocolo}}, {{telefone}}...) work in the system block, the prompt and the internal base:
# in a conversation they get its values, in the preview they stay as variables.
# {{agente_<função>}} (agente_suporte...) is the name of the active agent of that role.
class AiAgents::PromptBuilder
  TEMPLATE = Rails.root.join('config/agent_templates/system_block.md.liquid')
  # Goes last: what changes in every conversation stays after the text that repeats, so the
  # AI services can reuse (cache) the start of the prompt and charge less for it
  CONTEXT_TEMPLATE = Rails.root.join('config/agent_templates/context_block.md.liquid')
  AGENTS_VARIABLE = '{{agentes_disponiveis}}'.freeze
  # Fields of a JSON item meant for the system, never for the conversation
  INTERNAL_KEY = /_internos?\z/
  CHARS_PER_TOKEN = 4.0
  # The variables of the conversation context, also listed on the Agents screen
  VARIABLES = %w[telefone nome_whatsapp protocolo data_hora empresa agente cliente contrato vencimentos].freeze
  ROLE_VARIABLE = /\{\{\s*agente_([a-z0-9_]+)\s*\}\}/

  pattr_initialize [:agent!, { context: {} }]

  def perform
    text = [system_block, own_prompt, section(I18n.t('ai_agents.prompt.internal_base'), with_variables(agent.internal_base)),
            knowledge_section, context_block]
           .compact_blank.join("\n\n")
    { prompt: text, tokens: (text.length / CHARS_PER_TOKEN).ceil, knowledge: knowledge_summary }
  end

  private

  def account
    agent.account
  end

  def system_block
    variables = context_values.merge(
      'agent_name' => agent.name, 'agent_role' => agent.role, 'company' => account.name,
      'agents_list' => agents_in_prompt? ? '' : agents_list, 'reasons_list' => reasons_list
    )
    Liquid::Template.parse(TEMPLATE.read).render(variables).strip
  end

  def context_block
    Liquid::Template.parse(CONTEXT_TEMPLATE.read).render(context_values).strip
  end

  def own_prompt
    prompt = with_variables(agent.prompt)
    agents_in_prompt? ? prompt.gsub(AGENTS_VARIABLE, agents_list) : prompt
  end

  # {{protocolo}} and the other variables, with or without spaces inside the braces
  def with_variables(text)
    filled = text.to_s.gsub(/\{\{\s*(#{VARIABLES.join('|')})\s*\}\}/) { context_values[Regexp.last_match(1)] }
    filled.gsub(ROLE_VARIABLE) { agent_name_of(Regexp.last_match(1)) }
  end

  def agent_name_of(role)
    return agent.name if role == agent.role

    agents_by_role[role] || "{{agente_#{role}}}"
  end

  def agents_by_role
    @agents_by_role ||= account.ai_agents.active.where.not(id: agent.id).order(:id).pluck(:role, :name).reverse.to_h
  end

  def agents_in_prompt?
    agent.prompt.include?(AGENTS_VARIABLE)
  end

  def agents_list
    others = account.ai_agents.active.ordered.where.not(id: agent.id)
    return I18n.t('ai_agents.prompt.no_other_agents') if others.empty?

    others.map { |other| "- `#{other.role}` (#{other.name}): #{other.handoff_description.presence || '—'}" }.join("\n")
  end

  def reasons_list
    reasons = account.service_reasons.active.ordered
    return I18n.t('ai_agents.prompt.no_reasons') if reasons.empty?

    reasons.map { |reason| reason_line(reason) }.join("\n")
  end

  def reason_line(reason)
    line = "- #{reason.name}: #{reason.description}"
    reason.instructions.present? ? "#{line} O que fazer: #{reason.instructions}" : line
  end

  # In a conversation the context comes filled in; the preview keeps each variable as it is.
  # The company, the agent and the due days (Ferramentas) are the same in both.
  def context_values
    @context_values ||= VARIABLES.index_with do |key|
      context[key].presence || fixed_values[key] || "{{#{key}}}"
    end
  end

  def fixed_values
    { 'empresa' => account.name, 'agente' => agent.name, 'vencimentos' => due_days }
  end

  # "*5*, *10* ou *15*": the due days set in Ferramentas, as the agent offers them
  def due_days
    days = AgentToolSetting.for(account).due_day_ids.keys.sort.map { |day| "*#{day}*" }
    days.size > 1 ? "#{days[0..-2].join(', ')} ou #{days.last}" : days.first
  end

  def knowledge_items
    @knowledge_items ||= account.knowledge_articles.active.where(agent_mode: 'always').for_agent(agent.role).order(priority: :desc, title: :asc)
  end

  def knowledge_section
    return if knowledge_items.empty?

    items = knowledge_items.map { |item| "## #{item.title}\n#{item_content(item)}" }.join("\n\n")
    section(I18n.t('ai_agents.prompt.knowledge'), items)
  end

  def item_content(item)
    return item.content unless item.content_format == 'json'

    JSON.pretty_generate(without_internal(JSON.parse(item.content)))
  end

  def without_internal(value)
    case value
    when Hash then value.reject { |key, _| key.to_s.match?(INTERNAL_KEY) }.transform_values { |inner| without_internal(inner) }
    when Array then value.map { |inner| without_internal(inner) }
    else value
    end
  end

  # What the agent reads from the knowledge base, for the screen: always in the prompt, and
  # what the consultar_base_conhecimento tool may find
  def knowledge_summary
    searchable = account.knowledge_articles.active.where(agent_mode: 'search').for_agent(agent.role).order(:title)
    { always: knowledge_items.map(&:title), search: searchable.map(&:title) }
  end

  def section(title, body)
    return if body.blank?

    "# #{title}\n#{body}"
  end
end
