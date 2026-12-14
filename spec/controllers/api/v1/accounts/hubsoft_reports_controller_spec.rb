require 'rails_helper'

RSpec.describe 'HubSoft reports API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:base) { 'https://api.kznet.hubsoft.com.br' }
  let(:url) { "/api/v1/accounts/#{account.id}/hubsoft_reports" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: base, client_id: '89', client_secret: 'secret', username: 'api@kznet', password: 'pass')
    stub_request(:post, "#{base}/oauth/token").to_return(status: 200, body: { access_token: 'tok', expires_in: 2_592_000 }.to_json, headers: json)
  end

  it 'lists the connection log of a service login with its totals' do
    stub_request(:get, "#{base}/api/v1/integracao/cliente/extrato_conexao")
      .with(query: hash_including(busca: 'login', termo_busca: 'maria'))
      .to_return(status: 200, headers: json, body: {
        status: 'success',
        registros: [{ acctstarttimebr: '27/09/2026 18:14:08', acctstoptimebr: nil, framedipaddress: '10.99.1.152',
                      callingstationid: '58:10:8C:4B:FF:AA', download_megabytes: 4594.95, upload_megabytes: 156.12 }],
        estatisticas: { total_conexoes: 1, download_total: 4594.95, upload_total: 156.12 }
      }.to_json)

    get "#{url}/connection_log", params: { login: 'maria' }, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['payload'].first).to include('started_at' => '27/09/2026 18:14:08', 'stopped_at' => nil, 'ip' => '10.99.1.152')
    expect(response.parsed_body['totals']).to eq('connections' => 1, 'download_mb' => 4594.95, 'upload_mb' => 156.12)
  end

  it 'lists the invoices of the service paid in the last 120 days' do
    request = stub_request(:get, "#{base}/api/v1/integracao/cliente/financeiro")
              .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '7', apenas_pendente: 'nao',
                                          tipo_data: 'data_pagamento', data_inicio: 120.days.ago.to_date.iso8601))
              .to_return(status: 200, headers: json, body: {
                status: 'success',
                faturas: [
                  { id_fatura: 2, quitado: true, data_vencimento: '05/11/2026', data_pagamento: '04/11/2026', valor: 99.9,
                    valor_pago: 99.9, tipo_cobranca: 'pix' },
                  { id_fatura: 3, quitado: false, data_vencimento: '05/12/2026', data_pagamento: nil, valor: 99.9 }
                ]
              }.to_json)

    get "#{url}/paid_invoices", params: { service_id: 7 }, headers: agent.create_new_auth_token, as: :json

    expect(request).to have_been_requested
    expect(response.parsed_body['payload']).to eq([{ 'id' => 2, 'due_date' => '05/11/2026', 'paid_on' => '04/11/2026', 'amount' => 99.9,
                                                     'amount_paid' => 99.9, 'kind' => 'pix' }])
  end

  it 'checks coverage by coordinates and lists the nearest boxes with free ports' do
    viability = stub_request(:post, "#{base}/api/v1/integracao/mapeamento/viabilidade/consultar")
                .with(body: hash_including('tipo_busca' => 'coordenadas', 'latitude' => -12.97, 'longitude' => -38.5))
                .to_return(status: 200, headers: json, body: {
                  status: 'success',
                  resultado: { projetos: [{ busca: { elementos: { data: [
                    { caixa: 'CTO-2', distancia: '120.5m', disponiveis: 0 },
                    { caixa: 'CTO-1', distancia: '16.34m', disponiveis: 4 }
                  ] } } }] }
                }.to_json)

    post "#{url}/viability", params: { latitude: -12.97, longitude: -38.5 }, headers: agent.create_new_auth_token, as: :json

    expect(viability).to have_been_requested
    expect(response.parsed_body['viable']).to be(true)
    expect(response.parsed_body['boxes'].pluck('name')).to eq(%w[CTO-1 CTO-2])
  end

  it 'asks for the whole address before checking coverage by address' do
    post "#{url}/viability", params: { address: { endereco: 'Rua A', numero: '10' } }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq(I18n.t('hubsoft.errors.viability_address'))
  end

  it 'checks coverage by the typed address' do
    viability = stub_request(:post, "#{base}/api/v1/integracao/mapeamento/viabilidade/consultar")
                .with(body: hash_including('tipo_busca' => 'endereco', 'endereco' => hash_including('cidade' => 'Feira de Santana')))
                .to_return(status: 200, headers: json, body: { status: 'success', resultado: { projetos: [] } }.to_json)
    address = { endereco: 'Rua A', numero: '10', bairro: 'Centro', cidade: 'Feira de Santana', estado: 'BA' }

    post "#{url}/viability", params: { address: address }, headers: agent.create_new_auth_token, as: :json

    expect(viability).to have_been_requested
    expect(response.parsed_body).to eq('viable' => false, 'boxes' => [])
  end
end
