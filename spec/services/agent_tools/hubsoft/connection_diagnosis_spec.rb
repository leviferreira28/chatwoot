require 'rails_helper'

RSpec.describe AgentTools::Hubsoft::ConnectionDiagnosis do
  let(:zone) { Time.find_zone('America/Bahia') }
  let(:now) { zone.parse('2026-12-18 12:00:00') }

  def session(start, stop = nil)
    { 'acctstarttime' => start, 'acctstoptime' => stop }
  end

  def reading(rx_signal, at = '2026-12-18 11:00:00')
    { 'rx_signal' => rx_signal, 'tx_signal' => 2.1, 'created_at' => at }
  end

  def diagnose(sessions, readings, alert = nil)
    described_class.new(sessions: sessions, readings: readings, alert: alert, now: now).perform
  end

  it 'reads a stable online connection with good signal as nothing to do' do
    result = diagnose([session('2026-12-10 08:00:00')], [reading(-18.5)])

    expect(result).to include('status_conexao' => 'Online', 'nivel_sinal' => 'Excelente', 'rx_sinal' => '-18.50 dBm', 'dias_online_atual' => 8,
                              'severity' => 'media', 'action' => 'monitorar', 'recomendacao_tecnica' => nil, 'coleta_cpe_recente' => true)
  end

  it 'suggests a restart when the newest session ended, whatever order HubSoft sends' do
    sessions = [session('2026-12-18 09:00:00', '2026-12-18 10:00:00'), session('2026-12-17 08:00:00', '2026-12-18 08:55:00')]

    result = diagnose(sessions, [reading(-21)])

    expect(result).to include('status_conexao' => 'Offline', 'severity' => 'alta', 'recomendacao_tecnica' => 'reiniciar_cpe',
                              'action' => 'reiniciar_cpe', 'reconexoes_recentes' => 1)
  end

  it 'counts three reconnections in a day as constant drops' do
    sessions = [session('2026-12-18 06:00:00', '2026-12-18 07:00:00'), session('2026-12-18 07:05:00', '2026-12-18 08:00:00'),
                session('2026-12-18 08:02:00', '2026-12-18 09:00:00'), session('2026-12-18 09:09:00')]

    result = diagnose(sessions, [reading(-22)])

    expect(result).to include('quedas_constantes_recentes' => true, 'reconexoes_recentes' => 3, 'action' => 'reiniciar_cpe')
  end

  it 'never suggests a restart without optical signal or with a regional alert' do
    no_signal = diagnose([session('2026-12-18 09:00:00', '2026-12-18 10:00:00')], [reading(0)])
    alerted = diagnose([session('2026-12-18 09:00:00', '2026-12-18 10:00:00')], [reading(-20)], 'Manutenção na rede')

    expect(no_signal).to include('nivel_sinal' => 'Sem Sinal', 'severity' => 'critica', 'action' => 'escalar_tecnico', 'recomendacao_tecnica' => nil)
    expect(alerted).to include('alerta_ativo' => true, 'alerta_mensagem' => 'Manutenção na rede', 'recomendacao_tecnica' => nil)
  end

  it 'flags online without signal as inconsistent and knows nothing without a log' do
    expect(diagnose([session('2026-12-18 09:00:00')], [reading(0)])['dados_inconsistentes']).to be(true)
    expect(diagnose([], [])).to include('status_conexao' => 'Desconhecido', 'nivel_sinal' => 'Erro', 'dados_inconsistentes' => true)
  end

  it 'asks to check the signal when it is poor' do
    expect(diagnose([session('2026-12-17 08:00:00')], [reading(-27.3)])).to include('nivel_sinal' => 'Ruim', 'action' => 'validar_sinal')
  end
end
