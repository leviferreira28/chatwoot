require 'rails_helper'

RSpec.describe Assistant::OpenaiResponses do
  let(:credential) { create(:credential, provider: 'openai') }
  let(:client) { Assistant::LlmClient.new(credential: credential, model: 'gpt-6-luna', reasoning_effort: 'low') }
  let(:tool) do
    { name: 'listar_faturas_cliente', description: 'Lista as faturas',
      parameters: { type: 'object', properties: { cliente_id: { type: 'string' } }, required: [] } }
  end
  let(:output) do
    [{ 'type' => 'reasoning', 'id' => 'rs_1', 'encrypted_content' => 'xyz' },
     { 'type' => 'function_call', 'call_id' => 'call_1', 'name' => 'listar_faturas_cliente', 'arguments' => '{"cliente_id":null}' }]
  end

  it 'asks the Responses API with the reasoning effort and strict tools' do
    request = stub_request(:post, 'https://api.openai.com/v1/responses').with do |req|
      body = JSON.parse(req.body)
      tool_sent = body['tools'].first
      body['reasoning'] == { 'effort' => 'low' } && body['tool_choice'] == 'auto' && body['store'] == false &&
        tool_sent['strict'] == true && tool_sent['parameters']['required'] == ['cliente_id'] &&
        tool_sent['parameters']['properties']['cliente_id']['type'] == %w[string null]
    end.to_return(status: 200, body: { output: output }.to_json, headers: { 'Content-Type' => 'application/json' })

    answer = client.chat(system: 'sistema', messages: [{ role: 'user', content: 'oi' }], tools: [tool])

    expect(request).to have_been_made
    expect(answer[:tool_calls]).to eq([{ id: 'call_1', name: 'listar_faturas_cliente', arguments: {} }])
  end

  it 'asks for a JSON object when the caller wants the decision in JSON' do
    json_client = Assistant::LlmClient.new(credential: credential, model: 'gpt-6-luna', reasoning_effort: 'low', json_output: true)
    request = stub_request(:post, 'https://api.openai.com/v1/responses')
              .with do |req|
                body = JSON.parse(req.body)
                body['text'] == { 'format' => { 'type' => 'json_object' } } && body['input'].first['role'] == 'developer' &&
                  body['input'].first['content'].include?('JSON') && body['input'].second == { 'role' => 'user', 'content' => 'oi' }
              end
              .to_return(status: 200, body: { output: [] }.to_json, headers: { 'Content-Type' => 'application/json' })

    json_client.chat(system: 'Decida a resposta', messages: [{ role: 'user', content: 'oi' }], tools: [])

    expect(request).to have_been_made
  end

  it 'sends back the reasoning of the round with the tool result' do
    request = stub_request(:post, 'https://api.openai.com/v1/responses').with do |req|
      input = JSON.parse(req.body)['input']
      input.pluck('type').compact == %w[reasoning function_call function_call_output]
    end.to_return(status: 200, body: { output: [{ type: 'message', content: [{ type: 'output_text', text: '{"acao":"aguardar"}' }] }] }.to_json,
                  headers: { 'Content-Type' => 'application/json' })
    history = [{ role: 'user', content: 'oi' },
               { role: 'assistant', content: '', tool_calls: [], provider_items: output },
               { role: 'tool', tool_call_id: 'call_1', content: '{"success":true}' }]

    answer = client.chat(system: 'sistema', messages: history, tools: [tool])

    expect(request).to have_been_made
    expect(answer[:text]).to eq('{"acao":"aguardar"}')
  end
end
