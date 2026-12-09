# The installation's mail server, managed from the dashboard by super admins only.
class Api::V1::SmtpSettingsController < Api::BaseController
  before_action :ensure_super_admin
  before_action :fetch_smtp_setting

  def show; end

  def update
    attributes = smtp_setting_params
    # The form never shows the saved password, so a blank one keeps it
    attributes = attributes.except(:password) if attributes[:password].blank? && @smtp_setting.persisted?
    @smtp_setting.update!(attributes)
    render :show
  end

  # Sends synchronously so the admin sees the server's answer right away
  def test
    return render_could_not_create_error(I18n.t('smtp_settings.test.not_configured')) unless @smtp_setting.persisted? && @smtp_setting.enabled?

    EmailDeliveryTestMailer.delivery_test(Current.user.email, Current.user.available_name).message.deliver
    render json: { message: I18n.t('smtp_settings.test.sent', email: Current.user.email) }
  rescue Net::SMTPError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    render_could_not_create_error(I18n.t('smtp_settings.test.failed', error: e.message.truncate(200)))
  end

  private

  def ensure_super_admin
    head :unauthorized unless Current.user.is_a?(SuperAdmin)
  end

  def fetch_smtp_setting
    @smtp_setting = SmtpSetting.first || SmtpSetting.new
  end

  def smtp_setting_params
    params.require(:smtp_setting).permit(:enabled, :address, :port, :security, :username, :password, :domain, :sender_name, :sender_email)
  end
end
