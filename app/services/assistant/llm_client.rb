# One turn of the agent's assistant with tools: sends the conversation so far and the tool
# definitions, and returns the text and the tool calls the model asked for. OpenAI, Groq and
# OpenAI-compatible services use chat completions with function tools; Anthropic its
# messages API with tool_use blocks. An OpenAI model given a reasoning effort (the AI agents)
# goes through the Responses API instead (Assistant::OpenaiResponses).
#
# Messages: { role: 'user'|'assistant', content:, tool_calls: [{ id:, name:, arguments: }] }
# and { role: 'tool', tool_call_id:, content: }.
class Assistant::LlmClient
  TIMEOUT_SECONDS = 90
  MAX_TOKENS = 2000
  # OpenAI reasoning models (gpt-6-luna and others) refuse function tools in chat completions
  # unless reasoning is off; the model is remembered so the next questions go straight
  REASONING_OFF_HINT = 'reasoning_effort'.freeze
  REASONING_OFF_CACHE = 'assistant:reasoning_off:%<endpoint>s:%<model>s'.freeze

  pattr_initialize [:credential!, :model!, { reasoning_effort: nil, cache_key: nil, json_output: false }]

  # { text:, tool_calls: [{ id:, name:, arguments: }] }
  def chat(system:, messages:, tools:)
    return responses_api.chat(system: system, messages: messages, tools: tools, post: method(:post)) if responses_api?

    anthropic? ? ask_anthropic(system, messages, tools) : ask_openai_style(system, messages, tools)
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
    raise Credentials::ChatCompletion::Error, e.message
  end

  private

  def anthropic?
    credential.provider == 'anthropic'
  end

  def responses_api?
    reasoning_effort.present? && credential.provider == 'openai'
  end

  def responses_api
    Assistant::OpenaiResponses.new(credential: credential, model: model, reasoning_effort: reasoning_effort, cache_key: cache_key,
                                   json_output: json_output)
  end

  def ask_openai_style(system, messages, tools)
    body = { model: model, messages: [{ role: 'system', content: system }] + messages.map { |message| openai_message(message) } }
    body[:tools] = tools.map { |tool| { type: 'function', function: tool } } if tools.any?
    answer = post_completion(body)
    message = answer.dig('choices', 0, 'message') || {}
    { text: message['content'].to_s, tool_calls: Array(message['tool_calls']).map { |call| openai_call(call) } }
  end

  def post_completion(body)
    return post_openai(body.merge(reasoning_effort: 'none')) if reasoning_off?

    post_openai(body)
  rescue Credentials::ChatCompletion::Error => e
    raise unless body[:tools] && !reasoning_off? && e.message.include?(REASONING_OFF_HINT)

    Rails.cache.write(reasoning_off_key, true, expires_in: 1.day)
    post_openai(body.merge(reasoning_effort: 'none'))
  end

  def post_openai(body)
    post("#{credential.endpoint}/chat/completions", body, { 'Authorization' => "Bearer #{credential.api_key}" })
  end

  def reasoning_off?
    Rails.cache.read(reasoning_off_key).present?
  end

  def reasoning_off_key
    format(REASONING_OFF_CACHE, endpoint: credential.endpoint, model: model)
  end

  def openai_message(message)
    case message[:role]
    when 'tool' then { role: 'tool', tool_call_id: message[:tool_call_id], content: message[:content] }
    when 'assistant'
      calls = Array(message[:tool_calls]).map do |call|
        { id: call[:id], type: 'function', function: { name: call[:name], arguments: call[:arguments].to_json } }
      end
      { role: 'assistant', content: message[:content].presence, tool_calls: calls.presence }.compact
    else { role: 'user', content: message[:content] }
    end
  end

  def openai_call(call)
    arguments = JSON.parse(call.dig('function', 'arguments').presence || '{}')
    { id: call['id'], name: call.dig('function', 'name'), arguments: arguments.is_a?(Hash) ? arguments : {} }
  rescue JSON::ParserError
    { id: call['id'], name: call.dig('function', 'name'), arguments: {} }
  end

  def ask_anthropic(system, messages, tools)
    body = { model: model, max_tokens: MAX_TOKENS, system: system, messages: anthropic_messages(messages) }
    body[:tools] = tools.map { |tool| { name: tool[:name], description: tool[:description], input_schema: tool[:parameters] } } if tools.any?
    answer = post("#{credential.endpoint}/messages", body,
                  { 'x-api-key' => credential.api_key, 'anthropic-version' => Credentials::Tester::ANTHROPIC_VERSION })
    anthropic_answer(Array(answer['content']))
  end

  def anthropic_answer(blocks)
    calls = blocks.select { |block| block['type'] == 'tool_use' }
    { text: blocks.select { |block| block['type'] == 'text' }.pluck('text').join("\n"),
      tool_calls: calls.map { |block| { id: block['id'], name: block['name'], arguments: block['input'] || {} } } }
  end

  # Tool results go back as user turns of tool_result blocks, grouped as Anthropic requires
  def anthropic_messages(messages)
    messages.each_with_object([]) do |message, result|
      block = anthropic_block(message)
      if message[:role] == 'tool' && result.last&.dig(:role) == 'user' && result.last[:content].is_a?(Array)
        result.last[:content] << block
      else
        result << { role: message[:role] == 'tool' ? 'user' : message[:role], content: Array.wrap(block) }
      end
    end
  end

  def anthropic_block(message)
    case message[:role]
    when 'tool' then { type: 'tool_result', tool_use_id: message[:tool_call_id], content: message[:content] }
    when 'assistant'
      text = message[:content].present? ? [{ type: 'text', text: message[:content] }] : []
      text + Array(message[:tool_calls]).map { |call| { type: 'tool_use', id: call[:id], name: call[:name], input: call[:arguments] } }
    else [{ type: 'text', text: message[:content].to_s }]
    end
  end

  def post(url, body, auth)
    response = HTTParty.post(url, body: body.to_json, headers: auth.merge('Content-Type' => 'application/json'), timeout: TIMEOUT_SECONDS)
    unless response.success?
      error = response.parsed_response.is_a?(Hash) ? response.parsed_response.dig('error', 'message') : nil
      raise Credentials::ChatCompletion::Error, "#{response.code}: #{error.presence || response.message}".truncate(300)
    end

    response.parsed_response
  end
end
