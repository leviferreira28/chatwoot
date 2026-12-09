# HubSoft data for the conversation panel: the contact's customers and services,
# invoices of a service, and trust unlock. Available to every agent of the account.
class Api::V1::Accounts::HubsoftController < Api::V1::Accounts::BaseController
  MAX_TRUST_UNLOCK_DAYS = 7
  INVOICE_LIMIT = 12

  before_action :fetch_setting
  before_action :fetch_conversation, only: [:customers, :trust_unlock]
  before_action :validate_search, only: [:customers]

  def customers
    customers = Hubsoft::CustomerLookupService.new(
      client: client, contact: @conversation&.contact, busca: params[:busca], termo: params[:termo]
    ).perform
    render json: { payload: customers }
  end

  def invoices
    response = client.get('cliente/financeiro', busca: 'id_cliente_servico', termo_busca: params.require(:service_id).to_i,
                                                apenas_pendente: 'sim', limit: INVOICE_LIMIT)
    render json: { payload: Array(response['faturas']).map { |invoice| present_invoice(invoice) } }
  end

  def trust_unlock
    days = params.require(:days).to_i
    return render_could_not_create_error(I18n.t('hubsoft.errors.days', max: MAX_TRUST_UNLOCK_DAYS)) unless days.between?(1, MAX_TRUST_UNLOCK_DAYS)

    message = Hubsoft::TrustUnlockService.new(
      client: client, user: Current.user, service_id: params.require(:service_id).to_i, days: days, conversation: @conversation
    ).perform
    render json: { message: message }
  end

  rescue_from Hubsoft::Client::Error do |error|
    render_could_not_create_error(error.message)
  end

  private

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

  def present_invoice(invoice)
    {
      id: invoice['id_fatura'], status: invoice['status'], amount: invoice['valor'], due_date: invoice['data_vencimento'],
      barcode: invoice['linha_digitavel'], pix: invoice['pix_copia_cola'], link: invoice['link']
    }
  end
end
