# Selects the contract the customer chose, among those the identification found. Tools that
# act on a service (unlock, restart, KzPlay login) use the selected one.
class AgentTools::Hubsoft::SelecionarContrato < AgentTools::Base
  NAME = 'selecionar_contrato'.freeze
  INTEGRATION = 'hubsoft'.freeze
  PARAMETERS = {
    type: 'object',
    properties: { contrato_id: { type: 'string', description: 'contrato_id escolhido, da lista de contratos do cliente' } },
    required: ['contrato_id']
  }.freeze

  def perform(arguments)
    refuse!(text('sem_lista')) if state.contracts.empty?

    contract = state.find_contract(arguments['contrato_id'].to_s.gsub(/\D/, ''))
    refuse!(text('nao_encontrado'), 'contratos_disponiveis' => state.contracts.map { |item| item.except('serial_equipamento') }) if contract.nil?

    state.store!('contrato_selecionado' => contract['contrato_id'])
    success(text('selecionado'), 'contrato_selecionado' => contract.except('serial_equipamento'))
  end
end
