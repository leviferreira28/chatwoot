# One turn through OpenAI's Responses API, the API the n8n agents used: the model reasons
# with the chosen effort before answering, and the tools are sent in strict mode with tool
# choice auto, so their arguments always follow the schema.
#
# Nothing is kept on OpenAI's side (store: false): the reasoning comes back encrypted and
# goes with the next round of the same turn, so the model keeps its line of thought between
# tool calls. The cache key groups the requests of one agent, whose long prompt OpenAI then
# reads from its cache (cheaper and faster). With json_output the final text is always a JSON
# object (the agents' decision), as the n8n agents' structured output. Messages use Assistant::LlmClient's shape; an assistant message may carry the
# raw output items of its round (provider_items), sent back as they came.
class Assistant::OpenaiResponses
  # OpenAI refuses the JSON format unless the input itself says "json" (the instructions don't
  # count), so a JSON answer starts the input with this line
  JSON_INSTRUCTION = { role: 'developer', content: 'Responda somente com um objeto JSON.' }.freeze

  pattr_initialize [:credential!, :model!, :reasoning_effort!, { cache_key: nil, json_output: false }]

  # { text:, tool_calls: [{ id:, name:, arguments: }], provider_items: }
  def chat(system:, messages:, tools:, post:)
    answer = post.call("#{credential.endpoint}/responses", body(system, messages, tools), auth)
    output = Array(answer['output'])
    { text: text_of(output), tool_calls: output.select { |item| item['type'] == 'function_call' }.map { |item| call_of(item) },
      provider_items: output }
  end

  private

  def auth
    { 'Authorization' => "Bearer #{credential.api_key}" }
  end

  def body(system, messages, tools)
    body = { model: model, instructions: system, input: input_of(messages),
             reasoning: { effort: reasoning_effort }, store: false, include: ['reasoning.encrypted_content'],
             prompt_cache_key: cache_key, text: json_output ? { format: { type: 'json_object' } } : nil }.compact
    return body if tools.empty?

    body.merge(tools: tools.map { |tool| strict_tool(tool) }, tool_choice: 'auto')
  end

  def input_of(messages)
    input = messages.flat_map { |message| input_items(message) }
    json_output ? [JSON_INSTRUCTION] + input : input
  end

  def input_items(message)
    case message[:role]
    when 'tool' then [{ type: 'function_call_output', call_id: message[:tool_call_id], output: message[:content].to_s }]
    when 'assistant' then message[:provider_items].presence || assistant_items(message)
    else [{ role: 'user', content: message[:content].to_s }]
    end
  end

  def assistant_items(message)
    text = message[:content].present? ? [{ role: 'assistant', content: message[:content] }] : []
    text + Array(message[:tool_calls]).map do |call|
      { type: 'function_call', call_id: call[:id], name: call[:name], arguments: call[:arguments].to_json }
    end
  end

  # Strict mode wants every property listed as required: an optional one may be null instead,
  # and the nulls are dropped again before the tool runs
  def strict_tool(tool)
    parameters = tool[:parameters]
    required = Array(parameters[:required]).map(&:to_s)
    properties = parameters[:properties].to_h do |name, schema|
      [name, required.include?(name.to_s) ? schema : nullable(schema)]
    end
    { type: 'function', name: tool[:name], description: tool[:description], strict: true,
      parameters: parameters.merge(properties: properties, required: properties.keys.map(&:to_s), additionalProperties: false) }
  end

  def nullable(schema)
    nullable = schema.merge(type: [schema[:type], 'null'])
    schema[:enum] ? nullable.merge(enum: schema[:enum] + [nil]) : nullable
  end

  def text_of(output)
    output.select { |item| item['type'] == 'message' }
          .flat_map { |item| Array(item['content']) }
          .select { |part| part['type'] == 'output_text' }
          .pluck('text').join("\n")
  end

  def call_of(item)
    arguments = JSON.parse(item['arguments'].presence || '{}')
    { id: item['call_id'], name: item['name'], arguments: arguments.is_a?(Hash) ? arguments.compact : {} }
  rescue JSON::ParserError
    { id: item['call_id'], name: item['name'], arguments: {} }
  end
end
