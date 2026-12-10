# The servers of the unofficial WhatsApp engines, managed from the dashboard by super
# admins only. One per engine; without one, the engine's variables apply.
class Api::V1::WhatsappQrServersController < Api::BaseController
  before_action :ensure_super_admin
  before_action :fetch_server, only: [:update, :test]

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

  # Lists the instances with the server key, which proves both the address and the key
  def test
    count = WhatsappQr::Client.instance_count(@server.provider)
    render json: { message: I18n.t('whatsapp_qr.test.success', count: count) }
  rescue WhatsappQr::Error => e
    render_could_not_create_error(I18n.t('whatsapp_qr.test.failed', error: e.message.truncate(200)))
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
