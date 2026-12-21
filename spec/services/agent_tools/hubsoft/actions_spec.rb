require 'rails_helper'

RSpec.describe 'AgentTools HubSoft actions' do # rubocop:disable RSpec/DescribeClass
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:client) { instance_double(Hubsoft::Client) }
  let(:simulate) { false }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Kaio', simulate: simulate) }
  let(:contract) do
    { 'contrato_id' => '5327', 'serial_equipamento' => 'SN1', 'possui_kzplay' => true, 'pppoe_login' => 'maria@15',
      'alerta' => 'Rede em manutenção' }
  end

  def run(name)
    AgentTools::Runner.new(context: context).perform(name, {})
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: 'https://api.kznet.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                    username: 'api@kznet', password: 'pass')
    allow(Hubsoft::Client).to receive(:new).and_return(client)
    context.state.store!('clientes' => [{ 'cliente_id' => '7', 'contratos' => [contract] }], 'contrato_selecionado' => '5327')
  end

  it 'unlocks for the days set and records it in the conversation' do
    AgentToolSetting.for(account).update!(config: { 'desbloqueio_dias' => '3' })
    allow(client).to receive(:post).and_return('msg' => 'Desbloqueado até 21/12')

    result = run('desbloqueio_confianca')

    expect(result['message']).to eq(I18n.t('agent_tools.tools.desbloqueio_confianca.feito', days: 3, result: 'Desbloqueado até 21/12'))
    expect(client).to have_received(:post).with('cliente/desbloqueio_confianca', { id_cliente_servico: '5327', dias_desbloqueio: '3' })
    expect(conversation.messages.activity.last.content).to include('Kaio', '5327')
  end

  it "passes on HubSoft's refusal as the reason" do
    allow(client).to receive(:post).and_raise(Hubsoft::Client::EmptyResult, 'Cliente já utilizou o desbloqueio este mês')

    expect(run('desbloqueio_confianca')).to include('success' => false, 'message' => 'Cliente já utilizou o desbloqueio este mês')
  end

  it 'restarts the equipment once per conversation' do
    allow(client).to receive(:post).and_return('msg' => 'CPE reiniciada')

    expect(run('reiniciar_cpe')['message']).to eq('CPE reiniciada')
    expect(run('reiniciar_cpe')['message']).to eq(I18n.t('agent_tools.tools.reiniciar_cpe.limite'))
    expect(client).to have_received(:post).once
  end

  it 'sends the KzPlay login to the customer without giving it to the model' do
    credentials = instance_double(Hubsoft::PppoeCredentialsService, perform: { login: 'maria@15', password: 'segredo' })
    allow(Hubsoft::PppoeCredentialsService).to receive(:new).and_return(credentials)

    result = run('enviar_login_kzplay')

    expect(result.to_json).not_to include('segredo', 'maria@15')
    expect(conversation.messages.outgoing.last.content).to include('maria@15', 'segredo')
    expect(AuditEntry.last).to have_attributes(action: 'kzplay_login_sent', screen: 'agent_tools')
  end

  it "diagnoses the selected contract from its PPPoE log and the equipment's readings" do
    history = [{ 'rx_signal' => -21.4, 'created_at' => 1.hour.ago.iso8601 }].to_json
    allow(client).to receive(:get).with('cliente/extrato_conexao', hash_including(busca: 'login', termo_busca: 'maria@15'))
                                  .and_return('registros' => [{ 'acctstarttime' => 2.days.ago.iso8601, 'acctstoptime' => nil }])
    allow(client).to receive(:get).with('rede/cpe/todos', hash_including(termo_busca: '5327'))
                                  .and_return('cpes' => [{ 'historico_parametros' => history }])

    result = run('diagnostico_conexao')

    expect(result['data']).to include('contrato_id' => '5327', 'status_conexao' => 'Online', 'nivel_sinal' => 'Normal', 'alerta_ativo' => true,
                                      'alerta_mensagem' => 'Rede em manutenção')
    expect(result['message']).to include(I18n.t('agent_tools.tools.diagnostico_conexao.confrontar_relato', address: '-')[0, 40])
  end

  context 'when simulating' do
    let(:simulate) { true }

    it 'only describes the actions' do
      allow(client).to receive(:post)
      messages_before = conversation.messages.count

      results = %w[desbloqueio_confianca reiniciar_cpe enviar_login_kzplay].map { |name| run(name)['message'] }

      expect(results).to eq([I18n.t('agent_tools.tools.desbloqueio_confianca.simulado', days: 2),
                             I18n.t('agent_tools.tools.reiniciar_cpe.simulado'), I18n.t('agent_tools.tools.enviar_login_kzplay.simulado')])
      expect(client).not_to have_received(:post)
      expect(conversation.messages.count).to eq(messages_before)
    end
  end
end
