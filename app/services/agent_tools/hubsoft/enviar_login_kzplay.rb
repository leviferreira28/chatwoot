# Sends the KzPlay login and password to the customer. They are the connection's (PPPoE)
# credentials, read from HubSoft only now and sent straight to the conversation: the model
# only learns that they were sent, and each sending is audited like "ver senha" in the
# HubSoft panel. Only for the selected contract, and only when it has a KzPlay package.
class AgentTools::Hubsoft::EnviarLoginKzplay < AgentTools::Base
  NAME = 'enviar_login_kzplay'.freeze
  INTEGRATION = 'hubsoft'.freeze
  CHANGES_DATA = true

  def perform(_arguments)
    contract = selected_contract!
    refuse!(text('sem_kzplay')) unless contract['possui_kzplay']
    return success(text('simulado')) if context.simulate || context.conversation.nil?

    credentials = Hubsoft::PppoeCredentialsService.new(client: hubsoft_client, service_id: contract['contrato_id']).perform
    sender.text(text('mensagem', login: credentials[:login], password: credentials[:password]))
    audit(credentials[:login])
    success(text('enviado'))
  end

  private

  def audit(login)
    conversation = context.conversation
    AuditEntry.record!(action: 'kzplay_login_sent', screen: 'agent_tools',
                       target: { record: conversation, label: "##{conversation.display_id} · #{login}", account_id: context.account.id })
  end
end
