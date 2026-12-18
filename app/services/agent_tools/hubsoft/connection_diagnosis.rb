# Reads a contract's connection the way the n8n diagnosis prompt did, but with fixed rules:
# the current PPPoE state only from the connection log (never from the contract or service
# status), the optical signal from the newest CPE reading, reconnections (a new session up
# to 10 minutes after the previous one ended), and from these a severity and the next step.
class AgentTools::Hubsoft::ConnectionDiagnosis
  RECONNECT_GAP = 10.minutes
  SHORT_SESSION = 15.minutes
  RECENT_RECONNECT = 3.days
  RECENT_READING = 24.hours

  pattr_initialize [:sessions!, :readings!, :alert, :now!]

  def perform
    connection_fields.merge(signal_fields).merge(
      'dados_inconsistentes' => inconsistent?, 'alerta_ativo' => alert.present?, 'alerta_mensagem' => alert.presence,
      'severity' => severity_level, 'recomendacao_tecnica' => restart? ? 'reiniciar_cpe' : nil, 'action' => next_step
    )
  end

  private

  def connection_fields
    { 'status_conexao' => pppoe_status, 'dias_online_atual' => days_online, 'reconexoes_recentes' => recent_reconnections.size,
      'reconexao_recente' => recent_reconnections.any?, 'quedas_constantes_recentes' => constant_drops? }
  end

  def signal_fields
    { 'nivel_sinal' => signal_level, 'rx_sinal' => dbm(latest_reading['rx_signal']), 'tx_sinal' => dbm(latest_reading['tx_signal']),
      'coleta_cpe_recente' => recent_reading? }
  end

  def ordered_sessions
    @ordered_sessions ||= begin
      parsed = sessions.filter_map do |session|
        started = time(session['acctstarttime'])
        { started: started, stopped: time(session['acctstoptime']) } if started
      end
      parsed.sort_by { |session| session[:started] }
    end
  end

  def current_session
    ordered_sessions.last
  end

  def pppoe_status
    return 'Desconhecido' if current_session.nil?

    current_session[:stopped].nil? ? 'Online' : 'Offline'
  end

  def online?
    pppoe_status == 'Online'
  end

  # Times of the sessions that started up to 10 minutes after the previous one ended
  def reconnections
    @reconnections ||= ordered_sessions.each_cons(2).filter_map do |previous, following|
      next if previous[:stopped].nil?

      gap = following[:started] - previous[:stopped]
      { at: following[:started], after_short: previous[:stopped] - previous[:started] < SHORT_SESSION } if gap.between?(0, RECONNECT_GAP)
    end
  end

  def recent_reconnections
    reconnections.select { |item| item[:at] >= now - RECENT_RECONNECT }
  end

  def constant_drops?
    last_day = reconnections.select { |item| item[:at] >= now - 1.day }
    last_week = reconnections.select { |item| item[:at] >= now - 7.days }
    last_day.size >= 3 || last_week.size >= 5 || last_day.count { |item| item[:after_short] } >= 2
  end

  def days_online
    ((now - current_session[:started]) / 1.day).floor if online?
  end

  def latest_reading
    @latest_reading ||= readings.select { |reading| reading['rx_signal'].present? }
                                .max_by { |reading| time(reading['created_at']) || Time.zone.at(0) } || {}
  end

  def recent_reading?
    read_at = time(latest_reading['created_at'])
    read_at.present? && read_at >= now - RECENT_READING
  end

  def signal_level
    rx = latest_reading['rx_signal']
    return 'Erro' if rx.blank?

    value = rx.to_f
    return 'Sem Sinal' if value.zero?
    return 'Erro' if value > -14
    return 'Excelente' if value > -20
    return 'Normal' if value > -25

    value > -30 ? 'Ruim' : 'Péssimo'
  end

  def inconsistent?
    (online? && signal_level == 'Sem Sinal') || (ordered_sessions.empty? && latest_reading.empty?)
  end

  # Restarting is a sensible next try when the connection is down or keeps dropping, never
  # without optical signal or during a regional alert
  def restart?
    return false if signal_level == 'Sem Sinal' || alert.present?
    return true if pppoe_status == 'Offline' || constant_drops?

    long_online_and_degraded?
  end

  def long_online_and_degraded?
    days_online.to_i >= 30 && (recent_reconnections.any? || signal_level == 'Ruim')
  end

  def critical?
    signal_level == 'Sem Sinal' || inconsistent? || (signal_level == 'Péssimo' && !online?)
  end

  def degraded?
    pppoe_status == 'Offline' || constant_drops?
  end

  def worth_watching?
    signal_level.in?(%w[Ruim Péssimo]) || days_online.to_i >= 8 || recent_reconnections.any?
  end

  def severity_level
    return 'critica' if critical?
    return 'alta' if degraded?

    worth_watching? ? 'media' : 'baixa'
  end

  def next_step
    return 'escalar_tecnico' if critical?
    return 'reiniciar_cpe' if restart?
    return 'validar_sinal' if signal_level.in?(%w[Ruim Péssimo Erro])

    worth_watching? ? 'monitorar' : 'sem_acao'
  end

  def dbm(value)
    format('%.2f dBm', value.to_f) if value.present?
  end

  # HubSoft sends "2026-12-18 10:00:00" in Brasília time, or ISO
  def time(value)
    return if value.blank?

    Time.find_zone('America/Bahia').parse(value.to_s)
  rescue ArgumentError
    nil
  end
end
