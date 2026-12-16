# Talks to an MCP server over Streamable HTTP (JSON-RPC by POST, answered as JSON or as a
# server-sent event stream): opens a session, lists the tools and calls one. Used for the
# agent's assistant tools, like n8n workflows published with the MCP Server Trigger.
class Mcp::Client
  PROTOCOL_VERSION = '2025-06-18'.freeze
  TIMEOUT_SECONDS = 30
  MAX_PAGES = 5

  class Error < StandardError; end

  pattr_initialize [:server!]

  def list_tools
    open_session
    tools = []
    cursor = nil
    MAX_PAGES.times do
      result = rpc('tools/list', cursor ? { cursor: cursor } : {})
      tools.concat(Array(result['tools']).map { |tool| tool.slice('name', 'description', 'inputSchema') })
      cursor = result['nextCursor']
      break if cursor.blank?
    end
    tools
  end

  # The tool's text answer; an error the tool reports comes back as Error
  def call_tool(name, arguments)
    open_session
    result = rpc('tools/call', { name: name, arguments: arguments || {} })
    text = Array(result['content']).filter_map { |part| part['text'] if part['type'] == 'text' }.join("\n")
    raise Error, text.presence || I18n.t('assistant.errors.tool_failed') if result['isError']

    text
  end

  private

  def open_session
    return if @session_ready

    rpc('initialize', { protocolVersion: PROTOCOL_VERSION, capabilities: {}, clientInfo: { name: 'KzChat', version: '1.0' } })
    post({ jsonrpc: '2.0', method: 'notifications/initialized' })
    @session_ready = true
  end

  def rpc(method, params)
    @request_id = @request_id.to_i + 1
    response = post({ jsonrpc: '2.0', id: @request_id, method: method, params: params })
    message = answer(response, @request_id)
    raise Error, message.dig('error', 'message') || I18n.t('assistant.errors.mcp_unreachable') if message['error'] || message['result'].nil?

    message['result']
  end

  def post(body)
    response = HTTParty.post(server.url, body: body.to_json, headers: headers, timeout: TIMEOUT_SECONDS)
    raise Error, "HTTP #{response.code}: #{response.message}" unless response.success?

    @session_id = response.headers['mcp-session-id'] if response.headers['mcp-session-id'].present?
    response
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
    raise Error, e.message
  end

  # A JSON answer, or the event of the stream that carries our request id
  def answer(response, id)
    return JSON.parse(response.body.to_s) unless response.headers['content-type'].to_s.include?('text/event-stream')

    stream_events(response).find { |message| message['id'] == id } || {}
  rescue JSON::ParserError
    raise Error, I18n.t('assistant.errors.mcp_unreachable')
  end

  def stream_events(response)
    lines = response.body.to_s.lines.select { |line| line.start_with?('data:') }
    lines.map { |line| JSON.parse(line.delete_prefix('data:').strip) }
  end

  def headers
    result = { 'Content-Type' => 'application/json', 'Accept' => 'application/json, text/event-stream',
               'MCP-Protocol-Version' => PROTOCOL_VERSION }
    result['Mcp-Session-Id'] = @session_id if @session_id
    result.merge(auth_header)
  end

  def auth_header
    key = server.credential&.api_key
    return {} if key.blank?

    { server.auth_header => server.auth_header.casecmp('Authorization').zero? ? "Bearer #{key}" : key }
  end
end
