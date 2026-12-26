require 'rails_helper'

describe Hubsoft::Client do
  let(:account) { create(:account) }
  let(:setting) do
    account.create_hubsoft_setting!(base_url: 'https://api.kz.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                    username: 'api@kz', password: 'pass')
  end
  let(:client) { described_class.new(setting) }
  let(:json) { { 'Content-Type' => 'application/json' } }

  # The client secret and password are encrypted at rest
  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    stub_request(:post, 'https://api.kz.hubsoft.com.br/oauth/token')
      .to_return(status: 200, body: { access_token: 'tok', expires_in: 2_592_000 }.to_json, headers: json)
  end

  it 'gets the token and searches with the query' do
    search = stub_request(:get, 'https://api.kz.hubsoft.com.br/api/v1/integracao/cliente')
             .with(query: { busca: 'cpf_cnpj', termo_busca: '01968967540' }, headers: { 'Authorization' => 'Bearer tok' })
             .to_return(status: 200, body: { status: 'success', clientes: [{ id_cliente: 1 }] }.to_json, headers: json)

    expect(client.get('cliente', busca: 'cpf_cnpj', termo_busca: '01968967540')['clientes']).to eq([{ 'id_cliente' => 1 }])
    expect(search).to have_been_requested
  end

  it 'posts the body as JSON' do
    post = stub_request(:post, 'https://api.kz.hubsoft.com.br/api/v1/integracao/cliente/atendimento')
           .with(body: { descricao: 'Sem sinal' }.to_json)
           .to_return(status: 200, body: { status: 'success' }.to_json, headers: json)

    client.post('cliente/atendimento', descricao: 'Sem sinal')

    expect(post).to have_been_requested
  end

  it 'treats "nothing found" as an empty result' do
    stub_request(:get, %r{/api/v1/integracao/cliente}).to_return(status: 200, body: { status: 'error', msg: 'Nenhum cliente' }.to_json,
                                                                headers: json)

    expect { client.get('cliente', busca: 'telefone', termo_busca: '1') }.to raise_error(Hubsoft::Client::EmptyResult)
  end

  it 'refuses a 422 with the fields HubSoft points out' do
    body = { message: 'Dados inválidos', errors: { data_nascimento: ['não é uma data válida'] } }
    stub_request(:post, %r{/api/v1/integracao/prospecto}).to_return(status: 422, body: body.to_json, headers: json)

    expect { client.post('prospecto', {}) }
      .to raise_error(Hubsoft::Client::Rejected, 'Dados inválidos → data_nascimento: não é uma data válida')
  end

  # The prospect route's real answer to a birth date as dd/mm/aaaa
  it 'keeps the reasons HubSoft lists with a 200 error' do
    body = { status: 'error', msg: 'Os dados fornecidos não são válidos', errors: ['O campo data nascimento não contém uma data válida.'] }
    stub_request(:post, %r{/api/v1/integracao/prospecto}).to_return(status: 200, body: body.to_json, headers: json)

    reason = 'Os dados fornecidos não são válidos → O campo data nascimento não contém uma data válida.'
    expect { client.post('prospecto', {}) }.to raise_error(Hubsoft::Client::EmptyResult, reason)
  end
end
