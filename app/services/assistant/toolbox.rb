# Every tool the agent's assistant has in a context: knowledge and KzChat help always;
# HubSoft when the integration is on; conversation actions inside a conversation; the MCP
# servers' tools. Tools the administrator switched off in Settings › IA are left out.
class Assistant::Toolbox
  class Error < StandardError; end

  pattr_initialize [:account!, :user!, :setting!, :conversation]

  def tools
    @tools ||= all_tools.reject { |tool| setting.disabled_tools.include?(tool.name) }
  end

  def find(name)
    tools.find { |tool| tool.name == name }
  end

  # An action the agent confirmed; recorded in the audit
  def execute!(name, arguments)
    tool = find(name)
    raise Error, I18n.t('assistant.errors.unknown_tool') unless tool&.action

    result = tool.call(arguments)
    audit(tool, arguments)
    result.to_s
  end

  # Names, kinds and descriptions for the switches of Settings › IA
  def catalog
    all_tools.map { |tool| { name: tool.name, description: tool.description, action: tool.action } }
  end

  private

  def all_tools
    @all_tools ||= Assistant::Tools::Knowledge.new(account: account).tools +
                   Assistant::Tools::Hubsoft.new(account: account, user: user, conversation: conversation).tools +
                   Assistant::Tools::Conversation.new(user: user, conversation: conversation).tools +
                   Assistant::Tools::Mcp.new(account: account).tools
  end

  def audit(tool, arguments)
    record = conversation || user
    AuditEntry.record!(action: 'assistant_action', screen: conversation ? 'conversation' : 'assistant',
                       target: { record: record, label: conversation ? "##{conversation.display_id}" : user.available_name, account_id: account.id },
                       details: { 'tool' => [nil, tool.name], 'arguments' => [nil, arguments.to_h.to_json.truncate(500)] })
  end
end
