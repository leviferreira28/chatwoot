# The licensing server sends the browser back here after the registration; the engine
# exchanges the code for its license and the super admin returns to the integration page
class Webhooks::WhatsappQrLicensesController < ActionController::Base
  def show
    data = WhatsappQr::LicenseState.read(params[:state])
    return head :bad_request if data.nil? || params[:code].blank?

    result = activate(data['provider'])
    redirect_to integration_page(data['account_id'], result), allow_other_host: false
  end

  private

  def activate(provider)
    WhatsappQr::License.new(provider).activate(params[:code])
    'active'
  rescue WhatsappQr::Error => e
    Rails.logger.warn "[WhatsApp QR] license activation of #{provider} failed: #{e.message}"
    'error'
  end

  def integration_page(account_id, result)
    "/app/accounts/#{account_id}/settings/integration/whatsapp-qr?license=#{result}"
  end
end
