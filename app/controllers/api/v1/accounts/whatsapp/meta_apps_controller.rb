# The Meta apps this account may create official WhatsApp channels with: the installation's
# own (when set up) and the ones the Super Admin allowed for it. Only what the browser needs
# to open the embedded signup goes out, never the secrets.
class Api::V1::Accounts::Whatsapp::MetaAppsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def index
    render json: { payload: [installation_app, *allowed_apps].compact }
  end

  private

  def installation_app
    app_id = GlobalConfigService.load('WHATSAPP_APP_ID', '')
    return if app_id.blank? || app_id == 'none'

    { id: nil, name: I18n.t('whatsapp.meta_apps.installation'), app_id: app_id,
      configuration_id: GlobalConfigService.load('WHATSAPP_CONFIGURATION_ID', '') }
  end

  def allowed_apps
    Current.account.meta_apps.order(:name).map do |meta_app|
      { id: meta_app.id, name: meta_app.name, app_id: meta_app.app_id, configuration_id: meta_app.configuration_id }
    end
  end
end
