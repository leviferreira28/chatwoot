require 'rails_helper'

RSpec.describe AiAgent do
  let(:account) { create(:account) }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'keeps the role in lowercase and refuses an unknown tool' do
    agent = account.ai_agents.new(name: 'Katia', role: ' Triagem ', tools: %w[obter_cliente_telefone inventada])

    expect(agent).not_to be_valid
    expect(agent.role).to eq('triagem')
    agent.tools = %w[obter_cliente_telefone]
    expect(agent).to be_valid
  end

  it 'refuses a credential or a default reason of another account' do
    other = create(:account)
    credential = Credential.create!(account: other, name: 'Outra', provider: 'openai', api_key: 'sk-test')
    reason = other.service_reasons.create!(name: 'duvidas')

    expect(account.ai_agents.new(name: 'Kaio', role: 'suporte', credential: credential)).not_to be_valid
    expect(account.ai_agents.new(name: 'Kaio', role: 'suporte', default_reason: reason)).not_to be_valid
  end

  it 'answers with the credential default model when none is chosen' do
    credential = Credential.create!(account: account, name: 'OpenAI', provider: 'openai', api_key: 'sk-test', default_model: 'gpt-x')
    agent = account.ai_agents.new(name: 'Julia', role: 'comercial', credential: credential)

    expect(agent.model_to_use).to eq('gpt-x')
    agent.model = 'gpt-y'
    expect(agent.model_to_use).to eq('gpt-y')
  end

  it 'tries the main model, then the fallbacks in order, each with its own credential' do
    openai = Credential.create!(account: account, name: 'OpenAI', provider: 'openai', api_key: 'sk-1', default_model: 'gpt-x')
    gemini = Credential.create!(account: account, name: 'Gemini', provider: 'gemini', api_key: 'g-1', default_model: 'gemini-y')
    deepseek = Credential.create!(account: account, name: 'DeepSeek', provider: 'deepseek', api_key: 'd-1')
    agent = account.ai_agents.create!(name: 'Katia', role: 'triagem', credential: openai,
                                      fallbacks: [{ credential_id: gemini.id }, { credential_id: deepseek.id, model: 'deepseek-chat' }])

    expect(agent.attempts).to eq([[openai, 'gpt-x'], [gemini, 'gemini-y'], [deepseek, 'deepseek-chat']])
    expect(deepseek.endpoint).to eq('https://api.deepseek.com/v1')
  end

  it 'refuses more than three fallbacks or a credential of another account' do
    other = Credential.create!(account: create(:account), name: 'Outra', provider: 'openai', api_key: 'sk-2')
    mine = Credential.create!(account: account, name: 'Minha', provider: 'openai', api_key: 'sk-3')

    expect(account.ai_agents.new(name: 'Kaio', role: 'suporte', fallbacks: [{ credential_id: other.id }])).not_to be_valid
    expect(account.ai_agents.new(name: 'Kaio', role: 'suporte', fallbacks: Array.new(4) { { credential_id: mine.id } })).not_to be_valid
  end
end
