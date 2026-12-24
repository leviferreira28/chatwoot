class Api::V1::Accounts::HubsoftSettingsController < Api::V1::Accounts::BaseController
  SECRET_FIELDS = %i[client_secret password].freeze

  before_action -> { check_authorization(AccountHubsoftSetting) }
  before_action :fetch_setting

  def show; end

  def update
    attributes = setting_params
    # The form never shows saved secrets, so blank ones keep them
    SECRET_FIELDS.each { |field| attributes = attributes.except(field) if attributes[field].blank? && @setting.persisted? }
    @setting.update!(attributes)
    render :show
  end

  # Erases the connection (address, user, keys, PIX); turning it off keeps them (enabled)
  def destroy
    @setting.destroy! if @setting.persisted?
    head :ok
  end

  def test
    return render_could_not_create_error(I18n.t('hubsoft.errors.not_configured')) unless @setting.persisted?

    Hubsoft::Client.new(@setting).fetch_token!
    render json: { message: I18n.t('hubsoft.test.success') }
  rescue Hubsoft::Client::Error => e
    render_could_not_create_error(e.message)
  end

  private

  def fetch_setting
    @setting = Current.account.hubsoft_setting || Current.account.build_hubsoft_setting
  end

  def setting_params
    params.require(:hubsoft_setting).permit(:enabled, :base_url, :client_id, :client_secret, :username, :password, :pix_key, :pix_key_type,
                                            :max_promise_days, :show_pppoe_password)
  end
end
