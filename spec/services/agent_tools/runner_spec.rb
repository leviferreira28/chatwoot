require 'rails_helper'

RSpec.describe AgentTools::Runner do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:client) { instance_double(Hubsoft::Client) }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Katia') }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: 'https://api.kznet.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                    username: 'api@kznet', password: 'pass')
    allow(Hubsoft::Client).to receive(:new).and_return(client)
  end

  def run(name, arguments = {})
    described_class.new(context: context).perform(name, arguments)
  end

  it 'does not run a tool turned off in the account and records the block' do
    AgentToolSetting.for(account).update!(disabled_tools: ['listar_faturas_cliente'])

    result = run('listar_faturas_cliente')

    expect(result['success']).to be(false)
    expect(result['message']).to eq(I18n.t('agent_tools.errors.disabled'))
    expect(account.agent_tool_runs.last).to have_attributes(tool: 'listar_faturas_cliente', status: 'blocked', agent: 'Katia')
  end

  it 'does not run a HubSoft tool when the integration is off' do
    account.hubsoft_setting.update!(enabled: false)

    expect(run('obter_cliente_telefone')['message']).to eq(I18n.t('agent_tools.errors.not_configured'))
  end

  it 'stops after the failed attempts allowed and asks for a hand-over' do
    allow(client).to receive(:get).and_raise(Hubsoft::Client::Error, 'timeout')

    first = run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '529.982.247-25')
    second = run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '529.982.247-25')
    third = run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '529.982.247-25')

    expect(first['acao']).to be_nil
    expect(second['acao']).to eq('escalar')
    expect(third).to include('acao' => 'escalar', 'message' => I18n.t('agent_tools.errors.attempts'))
    expect(client).to have_received(:get).twice
    expect(account.agent_tool_runs.order(:id).pluck(:status)).to eq(%w[failed failed blocked])
  end

  it 'does not count a refusal as a failed attempt, and keeps only the last digits of a CPF' do
    run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '111.111.111-12')

    record = account.agent_tool_runs.last
    expect(record.status).to eq('refused')
    expect(record.input['cpf_cnpj']).to eq('***1112')
    expect(context.state.counter('falhas:obter_cliente_cpf_cnpj')).to eq(0)
  end

  it 'writes the call in the conversation AI log' do
    run('selecionar_contrato', 'contrato_id' => '1')

    expect(conversation.ai_logs.last).to have_attributes(kind: 'tool', title: 'selecionar_contrato')
  end
end
