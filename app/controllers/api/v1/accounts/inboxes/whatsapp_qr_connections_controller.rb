# Session of an unofficial WhatsApp inbox: its state and QR code (polled by the settings
# page while the phone reads it), linking with a code, connecting and logging out.
class Api::V1::Accounts::Inboxes::WhatsappQrConnectionsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_connection

  rescue_from WhatsappQr::Error do |error|
    render json: { message: error.message }, status: :unprocessable_entity
  end

  def show
    render json: present(state_service.perform)
  end

  def connect
    render json: present(state_service.connect)
  end

  # Instead of the QR code: the user types this code on the phone (Zapo only)
  def pairing_code
    phone = params.require(:phone).to_s.gsub(/\D/, '')
    return render json: { message: I18n.t('whatsapp_qr.errors.pairing_phone') }, status: :unprocessable_entity unless phone.length.between?(10, 15)

    state_service.connect
    render json: { code: @connection.client.pairing_code(phone: phone) }
  end

  def logout
    render json: present(state_service.logout)
  end

  private

  def fetch_connection
    @connection = Current.account.inboxes.find(params[:inbox_id]).whatsapp_qr_connection
    raise ActiveRecord::RecordNotFound if @connection.nil?
  end

  def state_service
    WhatsappQr::ConnectionStateService.new(connection: @connection)
  end

  def present(state)
    state.merge(provider: @connection.provider, hybrid_transport: @connection.hybrid_transport?)
  end
end
