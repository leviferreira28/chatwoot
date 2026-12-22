# "Editar descrição" of an open HubSoft atendimento: rewrites its opening description, which is
# what the team reads when it opens the atendimento later (typically the AI summary of the whole
# conversation, in sections, reviewed by the agent), and closes it when asked, with its service
# orders. The conversation gets a note, and its record (hubsoft_ticket) is marked closed.
class Hubsoft::EditTicketService
  pattr_initialize [:client!, :conversation!, :user!, :ticket_id!, :description!, { close: false }]

  def perform
    response = client.put("atendimento/#{ticket_id.to_i}", { descricao: description, fechar_atendimento: close, parametros: { origem: 'KzChat' } })
    ticket = response['atendimento'] || {}
    protocol = ticket['protocolo'].presence || ticket_id
    note(protocol)
    mark_closed if close && recorded?(ticket)
    { message: response['msg'].presence || I18n.t('hubsoft.ticket.updated', protocol: protocol), protocol: protocol }
  end

  private

  def note(protocol)
    key = close ? 'hubsoft.ticket.activity_updated_closed' : 'hubsoft.ticket.activity_updated'
    conversation.messages.create!(account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
                                  content: I18n.t(key, agent: user.available_name, protocol: protocol))
  end

  def recorded?(ticket)
    record = conversation.additional_attributes.to_h['hubsoft_ticket']
    record.present? && (record['id'].to_s == ticket_id.to_s || record['protocol'].to_s == ticket['protocolo'].to_s)
  end

  def mark_closed
    attributes = conversation.additional_attributes.to_h
    conversation.update!(additional_attributes: attributes.merge('hubsoft_ticket' => attributes['hubsoft_ticket'].merge('open' => false)))
  end
end
