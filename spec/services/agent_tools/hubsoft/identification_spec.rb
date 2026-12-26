require 'rails_helper'

RSpec.describe 'AgentTools HubSoft identification' do # rubocop:disable RSpec/DescribeClass
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, phone_number: '+5575992511474') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:client) { instance_double(Hubsoft::Client) }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Katia') }

  def service(id, status = 'servico_habilitado', packages = [])
    { 'id_cliente_servico' => id, 'status' => 'Serviço Habilitado', 'status_prefixo' => status, 'nome' => 'Fibra 400',
      'login' => "cliente#{id}", 'senha' => 'segredo', 'phy_addr' => "SN#{id}", 'pacotes' => packages,
      'endereco_instalacao' => { 'endereco' => 'Rua A', 'numero' => '10', 'bairro' => 'Centro', 'cidade' => 'Serrinha', 'uf' => 'BA' } }
  end

  def customer(services)
    { 'id_cliente' => 7, 'nome_razaosocial' => 'Maria', 'cpf_cnpj' => '52998224725', 'tipo_pessoa' => 'pf', 'servicos' => services }
  end

  def run(name, arguments = {})
    AgentTools::Runner.new(context: context).perform(name, arguments)
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: 'https://api.kznet.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                    username: 'api@kznet', password: 'pass')
    allow(Hubsoft::Client).to receive(:new).and_return(client)
  end

  it 'finds the customer by phone, selects the only contract and never shows the password or serial' do
    allow(client).to receive(:get).and_return('clientes' => [customer([service(5327)])])

    result = run('obter_cliente_telefone')

    expect(result['success']).to be(true)
    expect(result['message']).to eq(I18n.t('agent_tools.customer.contrato_unico'))
    expect(result.to_json).not_to include('segredo', 'SN5327', '52998224725')
    expect(result.dig('data', 'clientes', 0, 'cpf_cnpj_final')).to eq('4725')
    expect(context.state.selected_contract['contrato_id']).to eq('5327')
    expect(client).to have_received(:get).with('cliente', hash_including(busca: 'telefone', termo_busca: '75992511474'))
  end

  it "lets the sales agent select the only contract itself, and opens the CPF's record in the panel" do
    context.agent_role = 'comercial'
    allow(client).to receive(:get).and_return('clientes' => [customer([service(5327)])])

    result = run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '529.982.247-25')

    expect(result['message']).to eq(I18n.t('agent_tools.customer.contrato_unico_sem_selecao'))
    expect(context.state.data['contrato_selecionado']).to be_nil
    expect(context.state.data['cliente_selecionado']).to eq('7')
    expect(conversation.reload.custom_attributes).to include('cpf_cnpj' => '52998224725')
    expect(conversation.custom_attributes).not_to have_key('hubsoft_servico_id')
  end

  it 'does not mark a record found only by phone among several' do
    other = customer([service(9)]).merge('id_cliente' => 8, 'cpf_cnpj' => '11144477735')
    allow(client).to receive(:get).and_return('clientes' => [customer([service(1)]), other])

    run('obter_cliente_telefone')

    expect(context.state.data['cliente_selecionado']).to be_nil
    expect(conversation.reload.custom_attributes).not_to have_key('cpf_cnpj')
  end

  it 'asks the customer to choose among a few contracts and leaves cancelled ones out' do
    services = [service(1), service(2, 'suspenso_debito'), service(3, 'servico_cancelado')]
    allow(client).to receive(:get).and_return('clientes' => [customer(services)])

    result = run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '529.982.247-25')

    expect(result['success']).to be(false)
    expect(result.dig('data', 'clientes', 0, 'contratos').pluck('contrato_id')).to eq(%w[1 2])
    expect(context.state.data['contrato_selecionado']).to be_nil
  end

  it 'asks the customer to choose the record when the phone has more than one' do
    other = customer([service(9)]).merge('id_cliente' => 8, 'nome_razaosocial' => 'Ana', 'cpf_cnpj' => '11144477735')
    allow(client).to receive(:get).and_return('clientes' => [customer([service(1)]), other])

    result = run('obter_cliente_telefone')

    expect(result['message']).to eq(I18n.t('agent_tools.customer.multiplos_cadastros'))
    expect(result.dig('data', 'clientes').pluck('cliente_id')).to eq(%w[7 8])
  end

  it 'gives the registration data a new installation reuses only for one record or after the whole CPF' do
    personal = { 'rg' => '1234567', 'rg_emissao' => 'SSP-BA', 'data_nascimento' => '1987-01-26', 'nome_mae' => 'Joana',
                 'email_principal' => 'maria@kznet.com.br', 'telefone_primario' => '(75) 99999-1234' }
    other = customer([service(9)]).merge('id_cliente' => 8, 'cpf_cnpj' => '11144477735')
    allow(client).to receive(:get).and_return('clientes' => [customer([service(1)]).merge(personal), other])

    expect(run('obter_cliente_telefone').dig('data', 'clientes').pluck('dados_cadastro')).to eq([nil, nil])
    result = run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '52998224725')

    expected = { 'rg' => '1234567', 'rg_emissor' => 'SSP-BA', 'data_nascimento' => '26/01/1987', 'nome_mae' => 'Joana',
                 'email' => 'maria@kznet.com.br', 'telefone' => '75999991234', 'uso' => AgentTools::Hubsoft::CustomerSearch::REUSE_NOTE }
    expect(result.dig('data', 'clientes', 0, 'dados_cadastro')).to eq(expected)
  end

  it 'asks for a hand-over above the contract limit' do
    AgentToolSetting.for(account).update!(config: { 'max_contratos' => '2' })
    allow(client).to receive(:get).and_return('clientes' => [customer([service(1), service(2), service(3)])])

    expect(run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '52998224725')['acao']).to eq('escalar')
  end

  it 'refuses an invalid CPF without asking HubSoft, and answers when nobody is found' do
    allow(client).to receive(:get).and_raise(Hubsoft::Client::EmptyResult, 'Nenhum cliente')

    expect(run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '123')['message']).to eq(I18n.t('agent_tools.tools.obter_cliente_cpf_cnpj.invalido'))
    expect(client).not_to have_received(:get)
    expect(run('obter_cliente_cpf_cnpj', 'cpf_cnpj' => '52998224725')['message'])
      .to eq(I18n.t('agent_tools.tools.obter_cliente_cpf_cnpj.nao_encontrado'))
  end

  it 'selects only a contract from the identification list' do
    allow(client).to receive(:get).and_return('clientes' => [customer([service(1), service(2)])])
    run('obter_cliente_telefone')

    expect(run('selecionar_contrato', 'contrato_id' => '99')['success']).to be(false)
    result = run('selecionar_contrato', 'contrato_id' => '2')
    expect(result.dig('data', 'contrato_selecionado', 'contrato_id')).to eq('2')
    expect(result.to_json).not_to include('SN2')
    expect(conversation.reload.custom_attributes['hubsoft_servico_id']).to eq(2)
  end

  it 'marks the contracts that have KzPlay' do
    kzplay = [{ 'pacote' => { 'descricao' => 'KzPlay Premium' } }]
    allow(client).to receive(:get).and_return('clientes' => [customer([service(1, 'servico_habilitado', kzplay)])])

    result = run('obter_cliente_telefone')

    expect(result.dig('data', 'clientes', 0, 'contratos', 0)).to include('possui_kzplay' => true, 'pacotes' => ['KzPlay Premium'])
  end
end
