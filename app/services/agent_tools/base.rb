# One tool of the AI agents. Each tool sets its NAME, the INTEGRATION it needs, whether it
# CHANGES_DATA (then a simulation only describes what it would do) and the JSON Schema of
# its PARAMETERS; the description the model reads and the rules shown on the Tools screen
# come from the locale files. A tool answers like the n8n flows did: success, message, data
# and, when the agent must hand over to a person, acao "escalar".
class AgentTools::Base
  CHANGES_DATA = false
  # Tools that receive personal data keep only the names of the fields in the call log
  LOG_INPUT = true
  PARAMETERS = { type: 'object', properties: {}, required: [] }.freeze

  pattr_initialize :context

  def self.tool_name
    self::NAME
  end

  def self.changes_data?
    self::CHANGES_DATA
  end

  def self.available?(account)
    case self::INTEGRATION
    when 'hubsoft' then account.hubsoft_setting&.enabled? || false
    else true
    end
  end

  def self.description
    I18n.t("agent_tools.tools.#{tool_name}.description")
  end

  def self.rules
    I18n.t("agent_tools.tools.#{tool_name}.rules")
  end

  # What the model receives to call the tool
  def self.definition
    { name: tool_name, description: description, parameters: self::PARAMETERS }
  end

  # What a simulation or a test session would have sent to the customer
  def previews
    sender.previews
  end

  private

  delegate :state, :setting, :hubsoft_client, to: :context

  def success(message, data = {})
    { 'success' => true, 'message' => message, 'data' => data }
  end

  def refuse!(message, data = {})
    raise AgentTools::Refusal.new(message, data)
  end

  def text(key, **values)
    I18n.t("agent_tools.tools.#{self.class.tool_name}.#{key}", **values)
  end

  def selected_contract!
    state.selected_contract || refuse!(I18n.t('agent_tools.errors.no_contract'))
  end

  def sender
    @sender ||= AgentTools::Sender.new(context)
  end
end
