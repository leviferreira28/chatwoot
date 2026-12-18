# Restarts the selected contract's equipment through HubSoft's CPE manager. At most the
# number of successful restarts per conversation set on the Tools screen (KzNet: one).
class AgentTools::Hubsoft::ReiniciarCpe < AgentTools::Base
  NAME = 'reiniciar_cpe'.freeze
  INTEGRATION = 'hubsoft'.freeze
  CHANGES_DATA = true
  COUNTER = 'reinicios'.freeze

  def perform(_arguments)
    contract = selected_contract!
    refuse!(text('limite')) if state.counter(COUNTER) >= setting.number('reinicios_por_atendimento')

    serial = contract['serial_equipamento'].presence || refuse!(text('sem_equipamento'))
    return success(text('simulado')) if context.simulate

    message = restart(serial)
    state.bump_counter!(COUNTER)
    sender.activity(text('atividade', agent: context.agent_name, contract: contract['contrato_id'], result: message))
    success(message)
  end

  private

  def restart(serial)
    response = hubsoft_client.post("rede/reiniciar_cpe/#{ERB::Util.url_encode(serial)}", {}, Hubsoft::RebootCpeService::RESTART_TIMEOUT_SECONDS)
    response['msg'].presence&.to_s || text('feito')
  rescue Hubsoft::Client::EmptyResult
    refuse!(text('manual'))
  end
end
