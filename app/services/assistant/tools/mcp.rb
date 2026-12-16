# The switched-on tools of the account's MCP servers (Settings › IA › Servidores MCP), as
# action tools: what an outside tool does isn't known, so the agent confirms each call
class Assistant::Tools::Mcp
  NAME_LIMIT = 64

  pattr_initialize [:account!]

  def tools
    account.mcp_servers.enabled.includes(:credential).flat_map do |server|
      server.active_tools.map { |definition| tool_for(server, definition) }
    end
  end

  private

  def tool_for(server, definition)
    Assistant::Tool.new(
      name: "mcp_#{server.id}_#{definition['name'].to_s.gsub(/[^a-zA-Z0-9_-]/, '_')}".first(NAME_LIMIT),
      description: "[#{server.name}] #{definition['description']}".truncate(1000),
      parameters: schema(definition['inputSchema']), action: true,
      handler: ->(arguments) { ::Mcp::Client.new(server: server).call_tool(definition['name'], arguments) }
    )
  end

  def schema(input_schema)
    input_schema.is_a?(Hash) && input_schema['type'] == 'object' ? input_schema : { type: 'object', properties: {} }
  end
end
