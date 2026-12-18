# Finds the customer by CPF/CNPJ, when the phone found nobody. The number is checked
# (check digits) before HubSoft is asked.
class AgentTools::Hubsoft::ObterClienteCpfCnpj < AgentTools::Base
  NAME = 'obter_cliente_cpf_cnpj'.freeze
  INTEGRATION = 'hubsoft'.freeze
  PARAMETERS = {
    type: 'object',
    properties: { cpf_cnpj: { type: 'string', description: 'CPF ou CNPJ informado pelo cliente, com ou sem pontuação' } },
    required: ['cpf_cnpj']
  }.freeze

  def perform(arguments)
    document = arguments['cpf_cnpj'].to_s.gsub(/\D/, '')
    refuse!(text('invalido')) unless BrazilianDocument.valid?(document)

    AgentTools::Hubsoft::CustomerSearch.new(context: context, busca: 'cpf_cnpj', termos: [document],
                                            not_found_message: text('nao_encontrado')).perform
  end
end
