# Opens a HubSoft atendimento (optionally with a service order) for the customer's
# service, on behalf of the conversation contact, and records the protocol in the
# conversation so the team can follow it. An agent who only wants to register a contact
# opens it already closed. A pending ticket of the same type on the service stops a second
# one from being opened.
class Hubsoft::OpenTicketService
  CLOSED_STATUS_PREFIXES = %w[resolvido finalizado fechado].freeze
  PENDING_LIMIT = 50

  pattr_initialize [:client!, :user!, :conversation!, :service_id!, :description!, :ticket_type_id, :open_order, { closed: false }]

  def perform
    ensure_no_pending_ticket!
    response = client.post('atendimento', payload)
    ticket = response['atendimento'] || {}
    message = response['msg'].presence || I18n.t('hubsoft.ticket.done', protocol: ticket['protocolo'])
    record_activity(ticket)
    { message: message, protocol: ticket['protocolo'] }
  end

  private

  def payload
    base = {
      id_cliente_servico: service_id.to_s, id_tipo_atendimento: ticket_type_id, descricao: description,
      nome: contact.name.presence || contact.phone_number, telefone: Hubsoft::CustomerLookupService.national_phone(contact.phone_number),
      email: contact.email
    }
    base.merge(closed ? closing_payload : { abrir_os: open_order }).compact
  end

  def closing_payload
    {
      id_atendimento_status: closed_status_id,
      parametros_fechamento: { descricao_fechamento: I18n.t('hubsoft.ticket.closing_description', agent: user.available_name) }
    }
  end

  def closed_status_id
    statuses = Array(client.get('configuracao/status_atendimento')['status_atendimento'])
    status = statuses.find { |item| CLOSED_STATUS_PREFIXES.include?(item['prefixo'].to_s.downcase) }
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_closed_status') if status.nil?

    status['id_atendimento_status']
  end

  def ensure_no_pending_ticket!
    return if ticket_type_id.blank?

    type_name = ticket_type_name
    pending = pending_tickets.find { |ticket| ticket['tipo_atendimento'].to_s.casecmp?(type_name.to_s) }
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.pending_ticket', protocol: pending['protocolo']) if pending && type_name
  end

  def ticket_type_name
    types = Array(client.get('configuracao/tipo_atendimento')['tipos_atendimento'])
    types.find { |type| type['id_tipo_atendimento'].to_i == ticket_type_id.to_i }&.dig('descricao')
  end

  def pending_tickets
    Array(client.get('cliente/atendimento', busca: 'id_cliente_servico', termo_busca: service_id.to_i, apenas_pendente: 'sim',
                                            limit: PENDING_LIMIT)['atendimentos'])
  rescue Hubsoft::Client::EmptyResult
    []
  end

  def contact
    conversation.contact
  end

  def record_activity(ticket)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t(activity_key, agent: user.available_name, protocol: ticket['protocolo'], type: ticket['tipo_atendimento'], service: service_id)
    )
  end

  def activity_key
    return 'hubsoft.ticket.activity_closed' if closed

    open_order ? 'hubsoft.ticket.activity_with_order' : 'hubsoft.ticket.activity'
  end
end
