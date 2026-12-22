# Opens a HubSoft atendimento (optionally with a service order) for the customer's
# service, on behalf of the conversation contact, and records the protocol in the
# conversation so the team can follow it. An agent who only wants to register a contact
# opens it already closed. A pending ticket of the same type on the service stops a second
# one from being opened (an error). With skip_pending (closing a conversation, the Suporte
# tab, AI agents) that ticket, or one of the same type opened today, is kept instead, with a
# note, as the conversation's record. Without a user (an AI agent) the author_name signs it.
class Hubsoft::OpenTicketService
  CLOSED_STATUS_PREFIXES = %w[resolvido finalizado fechado].freeze
  PENDING_LIMIT = 50

  pattr_initialize [:client!, :conversation!, :service_id!, :description!, :user, :author_name, :ticket_type_id, :open_order, :closing_description,
                    { closed: false, skip_pending: false }]

  def perform
    existing = existing_of_type
    return skipped(existing) if existing && skip_pending
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.pending_ticket', protocol: existing['protocolo']) if existing

    response = client.post('atendimento', payload)
    ticket = response['atendimento'] || {}
    message = response['msg'].presence || I18n.t('hubsoft.ticket.done', protocol: ticket['protocolo'])
    record_activity(ticket)
    remember(ticket, open: !closed)
    { message: message, protocol: ticket['protocolo'], id: ticket['id_atendimento'] }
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
      parametros_fechamento: { descricao_fechamento: closing_text }
    }
  end

  # What was done and how it ended (the AI summary's closing, reviewed), signed by who closed it
  def closing_text
    signature = I18n.t('hubsoft.ticket.closing_description', agent: author)
    closing_description.present? ? "#{closing_description}\n#{signature}" : signature
  end

  def closed_status_id
    statuses = Array(client.get('configuracao/status_atendimento')['status_atendimento'])
    status = statuses.find { |item| CLOSED_STATUS_PREFIXES.include?(item['prefixo'].to_s.downcase) }
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.no_closed_status') if status.nil?

    status['id_atendimento_status']
  end

  # The ticket of the same type already on the service: a pending one, or (when it may be kept
  # instead) one opened today, even if already closed
  def existing_of_type
    return if ticket_type_id.blank?

    type_name = ticket_type_name
    return if type_name.nil?

    pending_of_type(type_name) || (opened_today_of_type(type_name) if skip_pending)
  end

  def pending_of_type(type_name)
    tickets(pending: true).find { |ticket| same_type?(ticket, type_name) }
  end

  def opened_today_of_type(type_name)
    tickets(pending: false).find { |ticket| same_type?(ticket, type_name) && today?(ticket) }
  end

  def same_type?(ticket, type_name)
    ticket['tipo_atendimento'].to_s.casecmp?(type_name.to_s)
  end

  def today?(ticket)
    Date.parse(ticket['data_cadastro'].to_s) == Time.zone.today
  rescue Date::Error
    false
  end

  def skipped(existing)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t('hubsoft.ticket.activity_skipped', agent: author, protocol: existing['protocolo'], type: existing['tipo_atendimento'])
    )
    remember(existing, open: existing['data_fechamento'].blank?)
    protocol = existing['protocolo']
    { message: I18n.t('hubsoft.ticket.skipped', protocol: protocol), protocol: protocol, id: existing['id_atendimento'], skipped: true }
  end

  # The conversation's record in HubSoft (opened now or the one kept), which the close dialog
  # shows and the "required" setting asks for; an open one can still have its description
  # rewritten there (Hubsoft::EditTicketService)
  def remember(ticket, open:)
    record = { 'id' => ticket['id_atendimento'], 'protocol' => ticket['protocolo'], 'type' => ticket['tipo_atendimento'], 'open' => open }
    record = record.compact
    conversation.update!(additional_attributes: (conversation.additional_attributes || {}).merge('hubsoft_ticket' => record))
  end

  def author
    author_name.presence || user.available_name
  end

  def ticket_type_name
    types = Array(client.get('configuracao/tipo_atendimento')['tipos_atendimento'])
    types.find { |type| type['id_tipo_atendimento'].to_i == ticket_type_id.to_i }&.dig('descricao')
  end

  def tickets(pending:)
    Array(client.get('cliente/atendimento', busca: 'id_cliente_servico', termo_busca: service_id.to_i,
                                            apenas_pendente: pending ? 'sim' : 'nao', order_by: 'data_cadastro', order_type: 'desc',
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
      content: I18n.t(activity_key, agent: author, protocol: ticket['protocolo'], type: ticket['tipo_atendimento'], service: service_id)
    )
  end

  def activity_key
    return 'hubsoft.ticket.activity_closed' if closed

    open_order ? 'hubsoft.ticket.activity_with_order' : 'hubsoft.ticket.activity'
  end
end
