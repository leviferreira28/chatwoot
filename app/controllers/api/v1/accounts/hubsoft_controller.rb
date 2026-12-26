# HubSoft data for the conversation panel: the contact's customers and services,
# invoices of a service (sent as text, PIX or PDF), trust unlock, CPE restart and support
# tickets (atendimentos). Available to every agent of the account.
class Api::V1::Accounts::HubsoftController < Api::V1::Accounts::BaseController
  include OpenConversationRequired
  # The Suporte tab shows 5 at a time ("Mostrar mais") out of these
  TICKET_LIMIT = 30
  TICKET_TYPES_CACHE_TTL = 10.minutes

  before_action :fetch_setting, except: [:status]
  before_action :fetch_conversation,
                only: [:customers, :trust_unlock, :create_ticket, :update_ticket, :ticket_summary, :reboot_cpe, :send_invoice_pdf]
  before_action :ensure_open_conversation, only: [:trust_unlock, :create_ticket, :update_ticket, :reboot_cpe, :send_invoice_pdf]
  before_action :validate_search, only: [:customers]

  def customers
    customers = Hubsoft::CustomerLookupService.new(
      client: client, conversation: @conversation, busca: params[:busca], termo: params[:termo]
    ).perform
    render json: { payload: customers }
  end

  def invoices
    render json: { payload: client.open_invoices(params.require(:service_id)).map { |invoice| present_invoice(invoice) } }
  end

  def send_invoice_pdf
    params.require(:conversation_id)
    Hubsoft::SendInvoicePdfService.new(
      client: client, user: Current.user, conversation: @conversation, service_id: params.require(:service_id).to_i,
      invoice_id: params.require(:invoice_id).to_i, caption: params[:caption]
    ).perform
    head :ok
  end

  # Checks the CPE serial now and restarts it in a job; the result comes as an activity message
  def reboot_cpe
    service_id = params.require(:service_id).to_i
    serial = Hubsoft::RebootCpeService.new(client: client, user: Current.user, service_id: service_id, conversation: @conversation).serial
    Hubsoft::RebootCpeJob.perform_later(Current.account, Current.user, service_id, serial, @conversation)
    render json: { message: I18n.t('hubsoft.reboot_cpe.requested') }, status: :accepted
  end

  def trust_unlock
    days = params.require(:days).to_i
    max = @setting.promise_days_limit
    return render_could_not_create_error(I18n.t('hubsoft.errors.days', max: max)) unless days.between?(1, max)

    message = Hubsoft::TrustUnlockService.new(
      client: client, user: Current.user, service_id: params.require(:service_id).to_i, days: days, conversation: @conversation
    ).perform
    render json: { message: message }
  end

  # Tells the conversation panel whether to show the HubSoft tabs
  def status
    setting = Current.account.hubsoft_setting
    render json: { enabled: setting&.enabled? || false, max_promise_days: setting&.promise_days_limit,
                   show_pppoe_password: setting&.pppoe_password_visible? }
  end

  # open=true lists only the atendimentos HubSoft still keeps pending (by their status there)
  def tickets
    pending = ActiveModel::Type::Boolean.new.cast(params[:open]) ? 'sim' : 'nao'
    response = client.get('cliente/atendimento', busca: 'id_cliente_servico', termo_busca: params.require(:service_id).to_i,
                                                 apenas_pendente: pending, order_by: 'data_cadastro', order_type: 'desc', limit: TICKET_LIMIT)
    render json: { payload: Array(response['atendimentos']).map { |ticket| present_ticket(ticket) } }
  end

  def ticket_types
    types = Rails.cache.fetch("hubsoft_ticket_types:#{@setting.account_id}:#{@setting.updated_at.to_i}", expires_in: TICKET_TYPES_CACHE_TTL) do
      Array(client.get('configuracao/tipo_atendimento')['tipos_atendimento']).map do |type|
        { id: type['id_tipo_atendimento'], name: type['descricao'] }
      end
    end
    render json: { payload: types }
  end

  def create_ticket
    params.require(:conversation_id)
    result = Hubsoft::OpenTicketService.new(
      client: client, user: Current.user, conversation: @conversation, service_id: params.require(:service_id).to_i,
      ticket_type_id: params[:ticket_type_id].presence&.to_i, description: params.require(:description),
      closing_description: params[:closing_description].presence,
      open_order: flag(:open_order), closed: flag(:closed), skip_pending: flag(:skip_pending)
    ).perform
    render json: result
  end

  # "Editar descrição" of an open atendimento: its description rewritten, and closed if asked
  def update_ticket
    params.require(:conversation_id)
    result = Hubsoft::EditTicketService.new(
      client: client, conversation: @conversation, user: Current.user, ticket_id: params.require(:ticket_id),
      description: params.require(:description), close: flag(:close)
    ).perform
    render json: result
  end

  # "Gerar resumo": the AI writes the description from the whole conversation, in sections
  def ticket_summary
    params.require(:conversation_id)
    render json: Hubsoft::TicketSummary.new(conversation: @conversation).perform
  rescue Hubsoft::TicketSummary::Error => e
    render_could_not_create_error(e.message)
  end

  rescue_from Hubsoft::Client::Error do |error|
    render_could_not_create_error(error.message)
  end

  private

  def flag(name)
    ActiveModel::Type::Boolean.new.cast(params[name]) || false
  end

  def fetch_setting
    @setting = Current.account.hubsoft_setting
    render_could_not_create_error(I18n.t('hubsoft.errors.not_configured')) unless @setting&.enabled?
  end

  def fetch_conversation
    return if params[:conversation_id].blank?

    @conversation = Current.account.conversations.find_by!(display_id: params[:conversation_id])
    authorize(@conversation, :show?)
  end

  def validate_search
    return if params[:busca].blank? || (Hubsoft::CustomerLookupService::SEARCH_TYPES.include?(params[:busca]) && params[:termo].present?)

    render_could_not_create_error(I18n.t('hubsoft.errors.search'))
  end

  def client
    @client ||= Hubsoft::Client.new(@setting)
  end

  def present_ticket(ticket)
    orders = Array(ticket['ordens_servico'])
    {
      id: ticket['id_atendimento'], protocol: ticket['protocolo'], type: ticket['tipo_atendimento'], status: ticket['status'],
      opened_on: ticket['data_cadastro'], closed_on: ticket['data_fechamento'], description: ticket['descricao_abertura'],
      closing_description: ticket['descricao_fechamento'], responsible: ticket['usuario_responsavel'],
      orders: orders.map { |order| { number: order['numero_ordem_servico'], status: order['status'] } }
    }
  end

  def present_invoice(invoice)
    {
      id: invoice['id_fatura'], status: invoice['status'], amount: invoice['valor'], due_date: invoice['data_vencimento'],
      barcode: invoice['linha_digitavel'], pix: invoice['pix_copia_cola'], link: invoice['link']
    }
  end
end
