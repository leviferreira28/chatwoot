require 'rails_helper'

RSpec.describe 'AI agents API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent_user) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/ai_agents" }
  let(:inbox) { create(:inbox, account: account) }

  it 'creates, lists, updates and deletes an agent' do
    post url, params: { ai_agent: { name: 'Katia', role: 'triagem', tools: %w[obter_cliente_telefone] } },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    id = response.parsed_body['id']

    patch "#{url}/#{id}", params: { ai_agent: { handoff_description: 'fatura' } }, headers: admin.create_new_auth_token, as: :json
    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].first).to include('name' => 'Katia', 'handoff_description' => 'fatura',
                                                             'tools' => ['obter_cliente_telefone'])

    delete "#{url}/#{id}", headers: admin.create_new_auth_token, as: :json
    expect(account.ai_agents.count).to eq(0)
  end

  it "saves and removes the agent's photo for its messages" do
    agent = account.ai_agents.create!(name: 'Katia', role: 'triagem')
    photo = Rack::Test::UploadedFile.new(Rails.root.join('spec/assets/avatar.png'), 'image/png')

    post "#{url}/#{agent.id}/avatar", params: { avatar: photo }, headers: admin.create_new_auth_token
    expect(response.parsed_body['avatar_url']).to be_present
    expect(agent.reload.avatar).to be_attached

    delete "#{url}/#{agent.id}/avatar", headers: admin.create_new_auth_token, as: :json
    expect(agent.reload.avatar).not_to be_attached
  end

  it 'previews the prompt of the form as it is, without saving' do
    post "#{url}/preview", params: { ai_agent: { name: 'Julia', role: 'comercial', prompt: 'Você vende planos.' } },
                           headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['prompt']).to include('Você é Julia', 'Você vende planos.')
    expect(account.ai_agents.count).to eq(0)
  end

  describe 'model test' do
    let(:credential) { create(:credential, account: account, provider: 'openai', api_key: 'sk-test-123456') }
    let(:completions) { 'https://api.openai.com/v1/chat/completions' }

    it 'says the model answered' do
      stub_request(:post, completions).to_return(status: 200, headers: { 'Content-Type' => 'application/json' },
                                                 body: { choices: [{ message: { content: 'ok' } }] }.to_json)

      post "#{url}/test_model", params: { credential_id: credential.id, model: 'gpt-test' },
                                headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body).to eq('ok' => true)
    end

    it "gives the service's reason when the model fails" do
      stub_request(:post, completions).to_return(status: 404, headers: { 'Content-Type' => 'application/json' },
                                                 body: { error: { message: 'model not found' } }.to_json)

      post "#{url}/test_model", params: { credential_id: credential.id, model: 'nao-existe' },
                                headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['ok']).to be(false)
      expect(response.parsed_body['error']).to include('model not found')
    end

    it 'is for administrators only' do
      post "#{url}/test_model", params: { credential_id: credential.id, model: 'gpt-test' },
                                headers: agent_user.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  it 'turns channels on with the first agent and off again' do
    katia = account.ai_agents.create!(name: 'Katia', role: 'triagem')

    patch "#{url}/channels", params: { channels: [{ inbox_id: inbox.id, ai_agent_id: katia.id }] },
                             headers: admin.create_new_auth_token, as: :json
    expect(inbox.reload.ai_agent_inbox.ai_agent).to eq(katia)
    expect(response.parsed_body['channels']).to include(a_hash_including('inbox_id' => inbox.id, 'ai_agent_id' => katia.id))

    patch "#{url}/channels", params: { channels: [{ inbox_id: inbox.id, ai_agent_id: nil }] },
                             headers: admin.create_new_auth_token, as: :json
    expect(inbox.reload.ai_agent_inbox).to be_nil
  end

  it 'keeps a channel with its agent until it is turned off there' do
    katia = account.ai_agents.create!(name: 'Katia', role: 'triagem')
    kaio = account.ai_agents.create!(name: 'Kaio', role: 'suporte')
    AiAgentInbox.create!(account: account, inbox: inbox, ai_agent: katia)

    patch "#{url}/channels", params: { channels: [{ inbox_id: inbox.id, ai_agent_id: kaio.id }] },
                             headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to eq(I18n.t('ai_agents.channels.taken', channel: inbox.name, agent: 'Katia'))
    expect(inbox.reload.ai_agent_inbox.ai_agent).to eq(katia)
  end

  context 'with a channel that is the transport of a hybrid one' do
    include_context 'with WhatsApp QR encryption'

    let(:transport) { create(:whatsapp_qr_connection, inbox: create(:channel_api, account: account, webhook_url: nil).inbox) }
    let(:hybrid) do
      create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
    end

    before { hybrid.assign_hybrid_transport!(transport.inbox) }

    it 'says so and never turns an agent on there' do
      katia = account.ai_agents.create!(name: 'Katia', role: 'triagem')

      patch "#{url}/channels", params: { channels: [{ inbox_id: transport.inbox_id, ai_agent_id: katia.id }] },
                               headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(transport.inbox.reload.ai_agent_inbox).to be_nil

      get url, headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['channels']).to include(a_hash_including('inbox_id' => transport.inbox_id, 'transport_for' => hybrid.inbox.name))
    end
  end

  it 'says which channels also have an Agent Bot on' do
    bot = create(:agent_bot, account: account, name: 'Robô antigo')
    create(:agent_bot_inbox, agent_bot: bot, inbox: inbox, account: account)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['channels']).to include(a_hash_including('inbox_id' => inbox.id, 'agent_bot' => 'Robô antigo'))
  end

  it 'lists the ready-made agents' do
    get "#{url}/templates", headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['payload'].pluck('role')).to eq(%w[comercial suporte triagem])
  end

  it 'fills a template with the company data without saving, and keeps it on the agent' do
    post "#{url}/render_template", params: { key: 'triagem', values: { tv: false, cidades: 'Feira de Santana' } },
                                   headers: admin.create_new_auth_token, as: :json
    filled = response.parsed_body

    expect(filled).to include('template_key' => 'triagem', 'role' => 'triagem')
    expect(filled['template_values']).to include('tv' => '', 'cidades' => 'Feira de Santana')
    expect(filled['tools']).not_to include('enviar_login_kzplay')
    expect(account.ai_agents.count).to eq(0)

    post url, params: { ai_agent: filled.slice('name', 'role', 'prompt', 'template_key', 'template_values') },
              headers: admin.create_new_auth_token, as: :json
    expect(account.ai_agents.last).to have_attributes(template_key: 'triagem', template_values: include('cidades' => 'Feira de Santana'))
  end

  it 'shows the reserve model usage to administrators only' do
    get "#{url}/model_usage", params: { period: '7' }, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('agents' => [], 'items' => [], 'groups' => [])

    get "#{url}/model_usage", params: { period: '90' }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    get "#{url}/model_usage", headers: agent_user.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'merges a template with the form texts of an agent made before templates, and keeps the snapshot on save' do
    agent = account.ai_agents.create!(name: 'Júlia', role: 'comercial', prompt: "## Minha seção\nregra da empresa\n")
    post "#{url}/template_merge", params: { id: agent.id, key: 'comercial', values: {}, current: { prompt: agent.prompt, tools: [] } },
                                  headers: admin.create_new_auth_token, as: :json
    merged = response.parsed_body

    expect(merged['template_version']).to eq(AiAgents::Templates.versions['comercial'])
    expect(merged.dig('merge', 'prompt')).to include(include('key' => '## Minha seção', 'status' => 'mine'))
    expect(merged['merge']['prompt']).to all(include('status' => be_in(%w[same conflict mine])))

    patch "#{url}/#{agent.id}", params: { ai_agent: merged.slice('template_key', 'template_version', 'template_snapshot') },
                                headers: admin.create_new_auth_token, as: :json
    expect(agent.reload).to have_attributes(template_key: 'comercial', template_version: merged['template_version'])
    expect(agent.template_snapshot['prompt']).to eq(merged['prompt'])
  end

  it 'answers not found for an unknown template' do
    post "#{url}/render_template", params: { key: 'nenhum' }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'refuses agents' do
    get url, headers: agent_user.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
