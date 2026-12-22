require 'rails_helper'

describe Hubsoft::CustomerLookupService do
  let(:client) { instance_double(Hubsoft::Client) }
  let(:contact) { create(:contact, phone_number: '+5575992511474') }
  let(:conversation) { create(:conversation, account: contact.account, contact: contact) }
  let(:customer) { { 'id_cliente' => 9, 'nome_razaosocial' => 'Levi', 'servicos' => [] } }

  def search_for(phone)
    hash_including(busca: 'telefone', termo_busca: phone, relacoes: 'endereco_instalacao,endereco_cadastral,pacotes')
  end

  it 'tries the number without the ninth digit when HubSoft finds nothing' do
    allow(client).to receive(:get).with('cliente', search_for('75992511474')).and_raise(Hubsoft::Client::EmptyResult, 'Nenhum cliente')
    allow(client).to receive(:get).with('cliente', search_for('7592511474')).and_return('clientes' => [customer])

    result = described_class.new(client: client, conversation: conversation).perform

    expect(result.pluck(:name)).to eq(['Levi'])
  end

  it 'lists every registration of the number, saved with or without the ninth digit' do
    other = { 'id_cliente' => 12, 'nome_razaosocial' => 'Levi Empresa', 'servicos' => [] }
    allow(client).to receive(:get).with('cliente', search_for('75992511474')).and_return('clientes' => [customer, other])
    allow(client).to receive(:get).with('cliente', search_for('7592511474')).and_return('clientes' => [customer])

    result = described_class.new(client: client, conversation: conversation).perform

    expect(result.pluck(:name)).to eq(['Levi', 'Levi Empresa'])
  end

  it 'shows an empty list, not an error, when nobody matches' do
    allow(client).to receive(:get).and_raise(Hubsoft::Client::EmptyResult, 'Nenhum cliente')

    expect(described_class.new(client: client, conversation: conversation).perform).to eq([])
  end

  it 'names a service by its short installation address, or the registration one without it' do
    services = [
      { 'id_cliente_servico' => 1, 'nome' => 'Fibra 60Mb', 'velocidade_download' => '60 Mb', 'velocidade_upload' => '30 Mb',
        'endereco_instalacao' => { 'endereco' => 'Rua A', 'numero' => '161', 'bairro' => 'Centro', 'completo' => 'Rua A, 161 - Centro, Feira' } },
      { 'id_cliente_servico' => 2, 'nome' => 'Fibra 100Mb', 'endereco_instalacao' => nil,
        'endereco_cadastral' => { 'logradouro' => 'Av. B', 'numero' => '20', 'bairro' => 'Kalilândia' } }
    ]
    allow(client).to receive(:get).and_return('clientes' => [customer.merge('servicos' => services)])

    result = described_class.new(client: client, conversation: conversation).perform

    expect(result.first[:services].pluck(:address_short)).to eq(['Rua A, 161 - Centro', 'Av. B, 20 - Kalilândia'])
    expect(result.first[:services].map { |service| service.values_at(:download, :upload) }).to eq([['60 Mb', '30 Mb'], [nil, nil]])
  end

  it "shows each service's alert on it and keeps on the customer only the alerts of no service" do
    alerted = customer.merge('alerta' => true, 'alerta_mensagens' => ['Cliente com débito', 'Manutenção na rua '],
                             'servicos' => [{ 'id_cliente_servico' => 1, 'alerta' => true, 'alerta_mensagens' => ['Manutenção na rua'] },
                                            { 'id_cliente_servico' => 2, 'alerta' => false }])
    allow(client).to receive(:get).and_return('clientes' => [alerted])

    result = described_class.new(client: client, conversation: conversation).perform.first

    expect(result[:alert]).to eq('Cliente com débito')
    expect(result[:services].pluck(:alert)).to eq(['Manutenção na rua', nil])
  end

  it "has no customer alert when it only repeats the services' ones, as HubSoft sends it" do
    alerted = customer.merge('alerta' => true, 'alerta_mensagens' => ['Manutenção na rua'],
                             'servicos' => [{ 'id_cliente_servico' => 1, 'alerta' => true, 'alerta_mensagens' => ['Manutenção na rua'] }])
    allow(client).to receive(:get).and_return('clientes' => [alerted])

    expect(described_class.new(client: client, conversation: conversation).perform.first[:alert]).to be_nil
  end

  it 'searches a typed phone as area code + number, with and without the ninth digit' do
    allow(client).to receive(:get).with('cliente', search_for('75992511474')).and_return('clientes' => [customer])
    allow(client).to receive(:get).with('cliente', search_for('7592511474')).and_raise(Hubsoft::Client::EmptyResult, 'Nenhum cliente')

    result = described_class.new(client: client, conversation: conversation, busca: 'telefone', termo: '+55 (75) 99251-1474').perform

    expect(result.pluck(:name)).to eq(['Levi'])
    expect(described_class.national_phone('075 9251-1474')).to eq('7592511474')
  end

  it 'searches by the phone when asked, even with a service already chosen on the conversation' do
    conversation.update!(custom_attributes: { 'hubsoft_servico_id' => 77 })
    allow(client).to receive(:get).and_raise(Hubsoft::Client::EmptyResult, 'Nenhum cliente')
    allow(client).to receive(:get).with('cliente', search_for('75992511474')).and_return('clientes' => [customer])

    result = described_class.new(client: client, conversation: conversation, busca: 'telefone', termo: contact.phone_number).perform

    expect(result.pluck(:name)).to eq(['Levi'])
  end
end
