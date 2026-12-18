# Finds the customer by the conversation's WhatsApp number, with and without the mobile
# ninth digit, as the first step of an identification
class AgentTools::Hubsoft::ObterClienteTelefone < AgentTools::Base
  NAME = 'obter_cliente_telefone'.freeze
  INTEGRATION = 'hubsoft'.freeze

  def perform(_arguments)
    phone = Hubsoft::CustomerLookupService.national_phone(context.phone)
    refuse!(text('sem_telefone')) if phone.blank?

    AgentTools::Hubsoft::CustomerSearch.new(context: context, busca: 'telefone',
                                            termos: Hubsoft::CustomerLookupService.phone_variants(phone),
                                            not_found_message: text('nao_encontrado')).perform
  end
end
