# Unlocks the selected contract "em confiança" for the days set on the Tools screen. HubSoft's
# own answer is the message, in success and refusal; "Serviço Habilitado" means it was
# already unlocked. The team sees an activity line in the conversation.
class AgentTools::Hubsoft::DesbloqueioConfianca < AgentTools::Base
  NAME = 'desbloqueio_confianca'.freeze
  INTEGRATION = 'hubsoft'.freeze
  CHANGES_DATA = true
  ALREADY_ENABLED = 'Serviço Habilitado'.freeze

  def perform(_arguments)
    contract = selected_contract!
    days = setting.number('desbloqueio_dias')
    return success(text('simulado', days: days)) if context.simulate

    message = unlock(contract, days)
    sender.activity(text('atividade', agent: context.agent_name, contract: contract['contrato_id'], days: days, result: message))
    success(message.include?(ALREADY_ENABLED) ? message : text('feito', days: days, result: message))
  end

  private

  def unlock(contract, days)
    response = hubsoft_client.post('cliente/desbloqueio_confianca', { id_cliente_servico: contract['contrato_id'], dias_desbloqueio: days.to_s })
    response['msg'].presence || text('sem_mensagem')
  rescue Hubsoft::Client::EmptyResult => e
    refuse!(e.message.presence || text('recusado'))
  end
end
