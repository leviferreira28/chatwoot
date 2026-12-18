# Coverage at a full address the customer typed. The address is kept in the conversation
# state for the prospect registration.
class AgentTools::Hubsoft::ViabilidadeInstalacaoEndereco < AgentTools::Base
  NAME = 'viabilidade_instalacao_endereco'.freeze
  INTEGRATION = 'hubsoft'.freeze
  FIELDS = %w[logradouro numero bairro cidade uf].freeze
  PARAMETERS = {
    type: 'object',
    properties: {
      logradouro: { type: 'string', description: 'Rua, avenida ou travessa' }, numero: { type: 'string', description: 'Número' },
      bairro: { type: 'string', description: 'Bairro' }, cidade: { type: 'string', description: 'Cidade' },
      uf: { type: 'string', description: 'Sigla do estado, ex.: BA' }, cep: { type: 'string', description: 'CEP, se o cliente informou' }
    },
    required: FIELDS
  }.freeze

  def perform(arguments)
    address = arguments.slice(*FIELDS, 'cep').transform_values { |value| value.to_s.strip }
    refuse!(text('incompleto', fields: FIELDS.select { |field| address[field].blank? }.join(', '))) if FIELDS.any? { |field| address[field].blank? }

    viable = AgentTools::Hubsoft::ViabilityCheck.new(hubsoft_client, setting.number('viabilidade_raio')).by_address(hubsoft_address(address))
    state.store!('endereco_instalacao' => address.merge('viavel' => viable))
    return success(text('viavel'), 'viabilidade_instalacao' => true) if viable

    { 'success' => false, 'message' => text('inviavel'), 'acao' => 'escalar', 'data' => { 'viabilidade_instalacao' => false } }
  end

  private

  def hubsoft_address(address)
    { endereco: address['logradouro'], numero: address['numero'], bairro: address['bairro'], cidade: address['cidade'], estado: address['uf'] }
  end
end
