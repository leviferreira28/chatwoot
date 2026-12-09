# Opens a HubSoft atendimento (optionally with a service order) for the customer's
# service, on behalf of the conversation contact, and records the protocol in the
# conversation so the team can follow it.
class Hubsoft::OpenTicketService
  pattr_initialize [:client!, :user!, :conversation!, :service_id!, :description!, :ticket_type_id, :open_order]

  def perform
    response = client.post('atendimento', payload)
    ticket = response['atendimento'] || {}
    message = response['msg'].presence || I18n.t('hubsoft.ticket.done', protocol: ticket['protocolo'])
    record_activity(ticket)
    { message: message, protocol: ticket['protocolo'] }
  end

  private

  def payload
    {
      id_cliente_servico: service_id.to_s, id_tipo_atendimento: ticket_type_id, descricao: description,
      nome: contact.name.presence || contact.phone_number, telefone: Hubsoft::CustomerLookupService.national_phone(contact.phone_number),
      email: contact.email, abrir_os: open_order
    }.compact
  end

  def contact
    conversation.contact
  end

  def record_activity(ticket)
    key = open_order ? 'hubsoft.ticket.activity_with_order' : 'hubsoft.ticket.activity'
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t(key, agent: user.available_name, protocol: ticket['protocolo'], type: ticket['tipo_atendimento'], service: service_id)
    )
  end
end
