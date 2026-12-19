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
end
