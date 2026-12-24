# The servers of the unofficial WhatsApp engines, managed from the dashboard by super
# admins only. One per engine; without one (or once removed), the engine's variables apply.
class Api::V1::WhatsappQrServersController < Api::BaseController
  before_action :ensure_super_admin
  before_action :fetch_server, only: [:update, :destroy, :test, :license, :license_register]

  def index
    @servers = WhatsappQrServer::PROVIDERS.map { |provider| WhatsappQrServer.find_or_initialize_by(provider: provider) }
  end

  def update
    attributes = server_params
    # The form never shows the saved key, so a blank one keeps it
    attributes = attributes.except(:api_key) if attributes[:api_key].blank? && @server.persisted?
    @server.update!(attributes)
    render partial: 'api/v1/whatsapp_qr_servers/server', formats: [:json], locals: { server: @server }
  end

  # Back to the stack's own service (the engine's variables)
  def destroy
    @server.destroy! if @server.persisted?
    render partial: 'api/v1/whatsapp_qr_servers/server', formats: [:json],
           locals: { server: WhatsappQrServer.new(provider: @server.provider) }
  end

  # Lists the instances with the server key, which proves both the address and the key
  def test
    count = WhatsappQr::Client.instance_count(@server.provider)
    render json: { message: I18n.t('whatsapp_qr.test.success', count: count) }
  rescue WhatsappQr::Error => e
    render_could_not_create_error(I18n.t('whatsapp_qr.test.failed', error: e.message.truncate(200)))
  end

  def license
    render json: WhatsappQr::License.new(@server.provider).status
  rescue WhatsappQr::Error => e
    render json: { status: 'unknown', error: e.message }
  end

  # Starts the free activation: the browser goes to the licensing server and comes back
  # to the callback, which finishes it. The signed state ties the callback to this request.
  def license_register
    state = WhatsappQr::LicenseState.generate(provider: @server.provider, account_id: params.require(:account_id))
    url = WhatsappQr::License.new(@server.provider).register_url(webhooks_whatsapp_qr_license_url(state: state))
    render json: { register_url: url }
  rescue WhatsappQr::Error => e
    render_could_not_create_error(e.message)
  end

  private

  def ensure_super_admin
    head :unauthorized unless Current.user.is_a?(SuperAdmin)
  end

  def fetch_server
    provider = params[:id]
    raise ActiveRecord::RecordNotFound unless WhatsappQrServer::PROVIDERS.include?(provider)

    @server = WhatsappQrServer.find_or_initialize_by(provider: provider)
  end

  def server_params
    params.require(:whatsapp_qr_server).permit(:base_url, :api_key)
  end
end
