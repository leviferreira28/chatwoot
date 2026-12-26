require 'rails_helper'

RSpec.describe 'AgentTools HubSoft viability and prospect' do # rubocop:disable RSpec/DescribeClass
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:client) { instance_double(Hubsoft::Client) }
  let(:simulate) { false }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Julia', simulate: simulate) }
  let(:prospect) do
    { 'tipo_cadastro' => 'combo', 'nome_cliente' => 'Maria Souza', 'cpf_cnpj' => '529.982.247-25', 'telefone' => '(75) 99251-1474',
      'plano_id' => '171', 'plano_valor' => '144.99', 'dia_vencimento' => '10', 'periodo_instalacao' => 'manhã', 'portabilidade' => 'true',
      'numero_portabilidade' => '75991112222', 'nome_mae' => 'Ana', 'rg' => '123' }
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
    AgentToolSetting.for(account).update!(config: { 'id_crm' => '4', 'vencimentos' => { '5' => '9', '10' => '4' } })
  end

  it 'checks an address with the radius set and keeps it for the registration' do
    allow(client).to receive(:post).and_return('resultado' => { 'projetos' => [{ 'id' => 1 }] })

    result = run('viabilidade_instalacao_endereco', 'logradouro' => 'Rua A', 'numero' => '10', 'bairro' => 'Centro', 'cidade' => 'Serrinha',
                                                    'uf' => 'BA', 'cep' => '48700-000')

    expect(result['success']).to be(true)
    expect(client).to have_received(:post).with('mapeamento/viabilidade/consultar', hash_including(tipo_busca: 'endereco', raio: 250))
    expect(context.state.data['endereco_instalacao']).to include('logradouro' => 'Rua A', 'viavel' => true)
  end

  it 'asks for a hand-over without coverage at a location, and gives the address to confirm' do
    allow(client).to receive(:post).and_return('resultado' => { 'projetos' => 'Nenhum Projeto foi compatível com a localização.' })
    AgentToolSetting.for(account).update!(google_maps_api_key: 'maps-key')
    geocoder = instance_double(GoogleMaps::ReverseGeocode, perform: { 'logradouro' => 'Rua B', 'cidade' => 'Serrinha' })
    allow(GoogleMaps::ReverseGeocode).to receive(:new).with('maps-key', -11.66, -39.0).and_return(geocoder)

    result = run('viabilidade_instalacao_coordenadas', 'latitude' => '-11.66', 'longitude' => '-39.0')

    expect(result).to include('success' => false, 'acao' => 'escalar')
    expect(result.dig('data', 'endereco', 'logradouro')).to eq('Rua B')
  end

  it 'registers the prospect once, with the CRM origin, the due-day id and the sale note, logging only field names' do
    context.state.store!('endereco_instalacao' => { 'logradouro' => 'Rua A', 'numero' => '10', 'bairro' => 'Centro', 'cep' => '48700000' })
    allow(client).to receive(:post).and_return('status' => 'success')

    expected = { 'id_crm' => '4', 'id_vencimento' => '4', 'tipo_pessoa' => 'pf', 'cpf_cnpj' => '52998224725', 'endereco' => 'Rua A',
                 'servico' => { 'id_servico' => '171', 'valor' => '144.99' }, 'observacao' => 'manhã | Portabilidade: sim | Número: 75991112222' }

    expect(run('cadastro_prospect', prospect)['success']).to be(true)
    expect(client).to have_received(:post).with('prospecto', hash_including(expected))
    expect(run('cadastro_prospect', prospect)['message']).to eq(I18n.t('agent_tools.tools.cadastro_prospect.ja_cadastrado'))
    expect(account.agent_tool_runs.order(:id).first.input.to_json).not_to include('Maria', '529')
  end

  it 'sends the plan value, the plan and the house number as HubSoft numbers' do
    context.state.store!('endereco_instalacao' => { 'logradouro' => 'Rua A', 'numero' => 'SN', 'bairro' => 'Centro', 'cep' => '48700000' })
    allow(client).to receive(:post).and_return('status' => 'success')

    run('cadastro_prospect', prospect.merge('plano_valor' => 'R$ 1.144,99', 'plano_id' => 'ID 171', 'tipo_cadastro' => 'fibra',
                                            'data_nascimento' => '26/01/1987'))

    expected = { 'numero' => '0', 'servico' => { 'id_servico' => '171', 'valor' => '1144.99' }, 'observacao' => 'manhã | Endereço sem número',
                 'data_nascimento' => '1987-01-26' }
    expect(client).to have_received(:post).with('prospecto', hash_including(expected))
  end

  it 'lets the agent fix the data after HubSoft refuses it' do
    context.state.store!('endereco_instalacao' => { 'logradouro' => 'Rua A', 'numero' => '10', 'bairro' => 'Centro', 'cep' => '48700000' })
    allow(client).to receive(:post).and_raise(Hubsoft::Client::Rejected, 'Dados inválidos → data_nascimento: não é uma data válida')

    expect(run('cadastro_prospect', prospect)['message']).to include('data_nascimento: não é uma data válida')
    expect(run('cadastro_prospect', prospect)['message']).not_to eq(I18n.t('agent_tools.tools.cadastro_prospect.incerto'))
    expect(client).to have_received(:post).twice
  end

  it 'refuses a due day the account has no id for, and blocks new attempts after an unclear answer' do
    context.state.store!('endereco_instalacao' => { 'logradouro' => 'Rua A', 'numero' => '10', 'bairro' => 'Centro', 'cep' => '48700000' })
    allow(client).to receive(:post).and_raise(Hubsoft::Client::Error, 'timeout')

    expect(run('cadastro_prospect', prospect.merge('dia_vencimento' => '20'))['message']).to include('5, 10')
    expect(run('cadastro_prospect', prospect)['acao']).to eq('escalar')
    expect(run('cadastro_prospect', prospect)['message']).to eq(I18n.t('agent_tools.tools.cadastro_prospect.incerto'))
    expect(client).to have_received(:post).once
  end

  context 'when simulating' do
    let(:simulate) { true }

    it 'shows the body that would go to HubSoft' do
      allow(client).to receive(:post)

      result = run('cadastro_prospect', prospect.merge('logradouro' => 'Rua C', 'numero' => '1', 'bairro' => 'Centro', 'cep' => '48700000'))

      expect(result.dig('data', 'body')).to include('nome_razaosocial' => 'Maria Souza', 'id_vencimento' => '4')
      expect(client).not_to have_received(:post)
    end
  end
end
