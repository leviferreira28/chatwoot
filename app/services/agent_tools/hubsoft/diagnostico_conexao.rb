# Checks the selected contract's connection now: the PPPoE sessions of the last days and the
# equipment's optical signal, read with the fixed rules of ConnectionDiagnosis. The alert is
# the HubSoft registration's warning (the same Katia shows in Gate 3).
class AgentTools::Hubsoft::DiagnosticoConexao < AgentTools::Base
  NAME = 'diagnostico_conexao'.freeze
  INTEGRATION = 'hubsoft'.freeze
  SESSION_LIMIT = 50
  SESSION_PERIOD_DAYS = 90
  CPE_LIMIT = 20

  def perform(_arguments)
    contract = selected_contract!
    diagnosis = AgentTools::Hubsoft::ConnectionDiagnosis.new(sessions: sessions(contract), readings: readings(contract),
                                                             alert: alert(contract), now: Time.current).perform
    # Kept for the escalation: a critical diagnosis reaches the team as urgent
    state.store!('diagnostico' => { 'contrato_id' => contract['contrato_id'], 'severity' => diagnosis['severity'] })
    success(summary(diagnosis, contract), diagnosis.merge('contrato_id' => contract['contrato_id']))
  end

  private

  # With the connection online, the agent is told to check a report or media of no connection
  # against the contract's address before concluding (n8n's diagnosis gave this guidance too)
  def summary(diagnosis, contract)
    summary = text('resumo', status: diagnosis['status_conexao'], signal: diagnosis['nivel_sinal'], severity: diagnosis['severity'],
                             action: diagnosis['action'])
    return summary unless diagnosis['status_conexao'] == 'Online'

    "#{summary} #{text('confrontar_relato', address: contract['endereco_instalacao'].presence || '-')}"
  end

  def sessions(contract)
    return [] if contract['pppoe_login'].blank?

    query = { busca: 'login', termo_busca: contract['pppoe_login'], limit: SESSION_LIMIT,
              data_inicio: SESSION_PERIOD_DAYS.days.ago.to_date.iso8601, data_fim: Date.current.iso8601 }
    Array(hubsoft_client.get('cliente/extrato_conexao', query)['registros'])
  rescue Hubsoft::Client::EmptyResult
    []
  end

  def readings(contract)
    response = hubsoft_client.get('rede/cpe/todos', busca: 'id_cliente_servico', termo_busca: contract['contrato_id'], pagina: 0,
                                                    itens_por_pagina: CPE_LIMIT)
    history = Array(response['cpes']).first.to_h['historico_parametros']
    history.is_a?(String) ? Array(JSON.parse(history)) : Array(history)
  rescue Hubsoft::Client::EmptyResult, JSON::ParserError
    []
  end

  def alert(contract)
    customer = state.customers.find { |item| Array(item['contratos']).any? { |other| other['contrato_id'] == contract['contrato_id'] } }
    [contract['alerta'], customer&.dig('alerta')].compact_blank.uniq.join(' • ').presence
  end
end
