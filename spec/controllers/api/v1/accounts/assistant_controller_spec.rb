require 'rails_helper'

RSpec.describe 'Assistant API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:credential) { create(:credential, account: account, provider: 'openai', api_key: 'sk-assist-123456') }
  let(:completions) { 'https://api.openai.com/v1/chat/completions' }
  let(:base) { "/api/v1/accounts/#{account.id}/assistant" }

  before { create(:inbox_member, user: agent, inbox: inbox) }

  def answer(message)
    { status: 200, body: { choices: [{ message: message }] }.to_json, headers: { 'Content-Type' => 'application/json' } }
  end

  def tool_call(name, arguments)
    { content: nil, tool_calls: [{ id: 'call_1', type: 'function', function: { name: name, arguments: arguments.to_json } }] }
  end

  it 'stays off until a credential is linked in Settings › IA' do
    get "#{base}/status", headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body).to eq('enabled' => false, 'name' => nil, 'avatar_url' => nil)

    post "#{base}/chat", params: { messages: [{ role: 'user', content: 'Oi' }] }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  context 'with the assistant linked' do
    before do
      account.ai_feature_settings.create!(feature: 'copilot', credential: credential, model: 'gpt-5.1', instructions: 'Seja breve.')
      account.knowledge_articles.create!(title: 'Horário', content: 'O suporte funciona das 8h às 22h, todos os dias.')
    end

    it "shows the mascot's name and picture set in Settings › IA to every agent" do
      admin = create(:user, account: account, role: :administrator)
      settings = "/api/v1/accounts/#{account.id}/ai_feature_settings/copilot"
      put settings, params: { ai_feature_setting: { credential_id: credential.id, assistant_name: 'K-Zé' } },
                    headers: admin.create_new_auth_token, as: :json
      post "#{settings}/avatar", params: { avatar: fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png') },
                                 headers: admin.create_new_auth_token

      get "#{base}/status", headers: agent.create_new_auth_token, as: :json
      expect(response.parsed_body).to include('enabled' => true, 'name' => 'K-Zé')
      expect(response.parsed_body['avatar_url']).to be_present

      post "#{settings}/avatar", params: { avatar: fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png') },
                                 headers: agent.create_new_auth_token
      expect(response).to have_http_status(:unauthorized)
    end

    it 'turns reasoning off when an OpenAI reasoning model refuses function tools' do
      refusal = { error: { message: 'Function tools with reasoning_effort are not supported for gpt-6-luna in /v1/chat/completions. ' \
                                    "To use function tools, use /v1/responses or set reasoning_effort to 'none'." } }
      stub_request(:post, completions)
        .to_return({ status: 400, body: refusal.to_json, headers: { 'Content-Type' => 'application/json' } }, answer({ content: 'Oi!' }))

      post "#{base}/chat", params: { messages: [{ role: 'user', content: 'Oi' }] }, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body).to eq('reply' => 'Oi!', 'pending_actions' => [])
      expect(a_request(:post, completions).with { |request| JSON.parse(request.body)['reasoning_effort'] == 'none' }).to have_been_made.once
    end

    it 'reads the knowledge base with a tool and answers' do
      stub_request(:post, completions)
        .to_return(answer(tool_call('search_knowledge_base', { query: 'horário suporte' })), answer({ content: 'Das 8h às 22h.' }))

      post "#{base}/chat", params: { messages: [{ role: 'user', content: 'Qual o horário do suporte?' }] },
                           headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body).to eq('reply' => 'Das 8h às 22h.', 'pending_actions' => [])
      expect(a_request(:post, completions).with { |request| request.body.include?('8h às 22h') && request.body.include?('Seja breve') })
        .to have_been_made
    end

    it 'asks the agent to confirm an action, and the confirmed action sends the message and is audited' do
      stub_request(:post, completions).to_return(answer(tool_call('send_message', { text: 'Olá! Seu técnico chega às 14h.' })))

      post "#{base}/chat", params: { conversation_id: conversation.display_id, messages: [{ role: 'user', content: 'Avise o cliente' }] },
                           headers: agent.create_new_auth_token, as: :json

      pending = response.parsed_body['pending_actions']
      expect(pending.first).to include('tool' => 'send_message', 'arguments' => { 'text' => 'Olá! Seu técnico chega às 14h.' })
      expect(conversation.messages.outgoing.count).to eq(0)

      post "#{base}/execute", params: { conversation_id: conversation.display_id, tool: 'send_message', arguments: pending.first['arguments'] },
                              headers: agent.create_new_auth_token, as: :json

      expect(conversation.messages.outgoing.last.content).to eq('Olá! Seu técnico chega às 14h.')
      expect(AuditEntry.last.slice(:action, :screen)).to eq('action' => 'assistant_action', 'screen' => 'conversation')
    end

    it "won't run a reading tool or a switched-off one as a confirmed action" do
      post "#{base}/execute", params: { tool: 'search_knowledge_base', arguments: { query: 'x' } }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
