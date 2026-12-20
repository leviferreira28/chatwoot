# Sends one of the invoices listed in this conversation, in the n8n flow's order: the summary,
# the PDF, then a few seconds apart the PIX QR code image and the PIX code (on the official
# WhatsApp API, the "Copy Pix code" button). Then the invoice's contract is selected silently,
# so the agent can check whether the service is suspended.
class AgentTools::Hubsoft::EnviarFaturaCliente < AgentTools::Base
  NAME = 'enviar_fatura_cliente'.freeze
  INTEGRATION = 'hubsoft'.freeze
  CHANGES_DATA = true
  PARAMETERS = {
    type: 'object',
    properties: { id_fatura: { type: 'string', description: 'id_fatura da fatura escolhida, da lista de listar_faturas_cliente' } },
    required: ['id_fatura']
  }.freeze

  def perform(arguments)
    invoice = state.find_invoice(arguments['id_fatura'].to_s.gsub(/\D/, '')) || refuse!(text('nao_listada'))
    info = details(invoice)

    sender.text(text('resumo', **info))
    send_pdf(invoice)
    send_pix(invoice, info)
    select_contract(invoice)
    sender.activity(text('atividade', agent: context.agent_name, due: invoice['vencimento'], amount: invoice['valor']))
    success(text('enviada'), contract_data)
  end

  private

  def details(invoice)
    { name: invoice['nome_razaosocial'], address: invoice['endereco_instalacao'], amount: invoice['valor'], due: invoice['vencimento'] }
  end

  def send_pdf(invoice)
    return sender.file(Struct.new(:filename).new(pdf_name(invoice))) if context.simulate || context.conversation.nil?

    sender.file(Hubsoft::InvoicePdfDownload.new(invoice['link']).upload(pdf_name(invoice)))
  end

  def send_pix(invoice, details)
    pix = invoice['pix_copia_cola']
    return if pix.blank?

    sender.paced('qrcode', { 'pix' => pix, 'caption' => text('qrcode') }, text('qrcode'))
    content = text('pix', **details, pix: pix)
    sender.paced('text', { 'content' => content, 'content_attributes' => pix_button(invoice, details, pix) }, content)
  end

  def pix_button(invoice, details, pix)
    { 'kz_interactive' => { 'type' => 'pix', 'code' => pix, 'body' => text('pix_botao', **details), 'text_body' => text('pix_texto', **details),
                            'amount' => invoice['valor'].to_f, 'invoice_id' => invoice['id_fatura'] } }
  end

  def pdf_name(invoice)
    "fatura-#{invoice['vencimento'].to_s.tr('/', '-')}.pdf"
  end

  def select_contract(invoice)
    state.store!('contrato_selecionado' => invoice['id_servico']) if state.find_contract(invoice['id_servico'])
  end

  def contract_data
    contract = state.selected_contract
    contract ? { 'contrato_selecionado' => contract.except('serial_equipamento') } : {}
  end
end
