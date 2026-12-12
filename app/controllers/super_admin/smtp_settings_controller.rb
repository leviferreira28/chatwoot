# The installation's outgoing mail server (password resets, invitations, sign-ups and system
# notices for every account), under Settings of the Super Admin panel.
class SuperAdmin::SmtpSettingsController < SuperAdmin::ApplicationController
  before_action :fetch_smtp_setting

  def show; end

  def update
    attributes = smtp_setting_params
    # The form never shows the saved password, so a blank one keeps it
    attributes = attributes.except(:password) if attributes[:password].blank? && @smtp_setting.persisted?

    if @smtp_setting.update(attributes)
      redirect_to super_admin_smtp_setting_path, notice: I18n.t('super_admin.smtp.saved')
    else
      flash.now[:alert] = @smtp_setting.errors.full_messages.to_sentence
      render :show, status: :unprocessable_entity
    end
  end

  # Sends synchronously so the admin sees the server's answer right away
  def test
    unless @smtp_setting.persisted? && @smtp_setting.enabled?
      return redirect_to super_admin_smtp_setting_path, alert: I18n.t('smtp_settings.test.not_configured')
    end

    EmailDeliveryTestMailer.delivery_test(current_super_admin.email, current_super_admin.available_name).message.deliver
    redirect_to super_admin_smtp_setting_path, notice: I18n.t('smtp_settings.test.sent', email: current_super_admin.email)
  rescue Net::SMTPError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    redirect_to super_admin_smtp_setting_path, alert: I18n.t('smtp_settings.test.failed', error: e.message.truncate(200))
  end

  private

  def fetch_smtp_setting
    @smtp_setting = SmtpSetting.first || SmtpSetting.new
  end

  def smtp_setting_params
    params.require(:smtp_setting).permit(:enabled, :address, :port, :security, :username, :password, :domain, :sender_name, :sender_email)
  end
end
