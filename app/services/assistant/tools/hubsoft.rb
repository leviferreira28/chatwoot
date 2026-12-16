# HubSoft tools of the agent's assistant: the conversation's customer, any customer, open
# invoices and atendimentos (reading); sending an invoice, the payment promise, opening an
# atendimento and restarting the equipment (actions, confirmed by the agent first). The
# same services the HubSoft panel uses, so the same rules apply.
class Assistant::Tools::Hubsoft
  include Assistant::Tools::Schema

  SEARCH_TYPES = Hubsoft::CustomerLookupService::SEARCH_TYPES
  TICKET_LIMIT = 5

  pattr_initialize [:account!, :user!, :conversation]

  def tools
    return [] unless setting&.enabled?

    reading_tools + (conversation ? action_tools : [])
  end

  private

  def setting
    @setting ||= account.hubsoft_setting
  end

  def client
    @client ||= Hubsoft::Client.new(setting)
  end

  def service_id
    integer('id_cliente_servico do serviço no HubSoft')
  end

  def reading_tools
    [
      tool('find_customer', 'Busca clientes no HubSoft por CPF/CNPJ, telefone (DDD + número), nome ou código do cliente.',
           object({ search_type: string('Tipo da busca', enum: SEARCH_TYPES), term: string('O que buscar') },
                  required: %w[search_type term]), :find_customer),
      tool('open_invoices', 'Lista as faturas em aberto de um serviço: vencimento, valor, situação, linha digitável e PIX.',
           object({ service_id: service_id }, required: ['service_id']), :open_invoices),
      tool('hubsoft_tickets', 'Lista os atendimentos do HubSoft de um serviço (os mais recentes).',
           object({ service_id: service_id, only_open: { type: 'boolean', description: 'Só os pendentes' } }, required: ['service_id']),
           :tickets)
    ] + conversation_tools
  end

  def conversation_tools
    return [] unless conversation

    [tool('conversation_customer', 'Cliente(s) do HubSoft desta conversa, com serviços, situação e conexão.', object, :conversation_customer)]
  end

  def action_tools
    [
      tool('send_invoice', 'Envia ao cliente, nesta conversa, uma fatura: em texto (linha digitável, PIX e link) ou o PDF.',
           object({ service_id: service_id, invoice_id: integer('id da fatura'), format: string('Formato', enum: %w[text pdf]) },
                  required: %w[service_id invoice_id format]), :send_invoice, action: true),
      tool('payment_promise', "Promessa de pagamento (desbloqueio em confiança) de um serviço suspenso, por 1 a #{max_days} dias.",
           object({ service_id: service_id, days: integer('Dias de desbloqueio') }, required: %w[service_id days]), :payment_promise,
           action: true),
      tool('open_hubsoft_ticket', 'Abre um atendimento no HubSoft para o serviço, com a descrição do problema.',
           object({ service_id: service_id, description: string('Descrição do atendimento') }, required: %w[service_id description]),
           :open_ticket, action: true),
      tool('restart_equipment', 'Reinicia o equipamento (ONU/roteador) do cliente pelo HubSoft.',
           object({ service_id: service_id }, required: ['service_id']), :restart_equipment, action: true)
    ]
  end

  def tool(name, description, parameters, handler, action: false)
    Assistant::Tool.new(name: name, description: description, parameters: parameters, action: action, handler: method(handler))
  end

  def find_customer(arguments)
    Hubsoft::CustomerLookupService.new(client: client, conversation: conversation, busca: arguments[:search_type],
                                       termo: arguments[:term]).perform.to_json
  end

  def conversation_customer(_arguments)
    Hubsoft::CustomerLookupService.new(client: client, conversation: conversation).perform.to_json
  end

  def open_invoices(arguments)
    client.open_invoices(arguments[:service_id].to_i).map do |invoice|
      invoice.slice('id_fatura', 'status', 'valor', 'data_vencimento', 'linha_digitavel', 'pix_copia_cola', 'link')
    end.to_json
  end

  def tickets(arguments)
    response = client.get('cliente/atendimento', busca: 'id_cliente_servico', termo_busca: arguments[:service_id].to_i,
                                                 apenas_pendente: arguments[:only_open] ? 'sim' : 'nao', order_by: 'data_cadastro',
                                                 order_type: 'desc', limit: TICKET_LIMIT)
    Array(response['atendimentos']).map { |ticket| ticket.slice('protocolo', 'tipo_atendimento', 'status', 'data_cadastro', 'descricao_abertura') }
                                   .to_json
  end

  def send_invoice(arguments)
    return send_invoice_pdf(arguments) if arguments[:format] == 'pdf'

    invoice = client.open_invoices(arguments[:service_id].to_i).find { |item| item['id_fatura'].to_i == arguments[:invoice_id].to_i }
    raise Assistant::Toolbox::Error, I18n.t('assistant.errors.invoice_not_found') if invoice.nil?

    Assistant::Tools::Conversation.new(user: user, conversation: conversation).send_text(invoice_text(invoice))
    I18n.t('assistant.results.invoice_sent')
  end

  def send_invoice_pdf(arguments)
    Hubsoft::SendInvoicePdfService.new(client: client, user: user, conversation: conversation, service_id: arguments[:service_id].to_i,
                                       invoice_id: arguments[:invoice_id].to_i).perform
    I18n.t('assistant.results.invoice_sent')
  end

  def invoice_text(invoice)
    I18n.t('assistant.invoice_message', due: invoice['data_vencimento'], amount: invoice['valor'],
                                        barcode: invoice['linha_digitavel'].presence || '-', pix: invoice['pix_copia_cola'].presence || '-',
                                        link: invoice['link'].presence || '-')
  end

  # The most days of a payment promise, set in Settings › Integrations › HubSoft
  def max_days
    setting.promise_days_limit
  end

  def payment_promise(arguments)
    days = arguments[:days].to_i
    raise Assistant::Toolbox::Error, I18n.t('hubsoft.errors.days', max: max_days) unless days.between?(1, max_days)

    Hubsoft::TrustUnlockService.new(client: client, user: user, service_id: arguments[:service_id].to_i, days: days,
                                    conversation: conversation).perform
  end

  def open_ticket(arguments)
    Hubsoft::OpenTicketService.new(client: client, user: user, conversation: conversation, service_id: arguments[:service_id].to_i,
                                   description: arguments[:description]).perform.to_json
  end

  def restart_equipment(arguments)
    service = arguments[:service_id].to_i
    serial = Hubsoft::RebootCpeService.new(client: client, user: user, service_id: service, conversation: conversation).serial
    Hubsoft::RebootCpeJob.perform_later(account, user, service, serial, conversation)
    I18n.t('hubsoft.reboot_cpe.requested')
  end
end
