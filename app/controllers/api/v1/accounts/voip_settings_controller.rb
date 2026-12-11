class Api::V1::Accounts::VoipSettingsController < Api::V1::Accounts::BaseController
  before_action -> { check_authorization(AccountVoipSetting) }
  before_action :fetch_voip_setting

  def show; end

  def update
    @voip_setting.update!(voip_setting_params)
    render :show
  end

  # For when the webhook address leaked; the PBX must then be updated with the new one
  def regenerate_webhook_token
    @voip_setting.regenerate_webhook_token
    render :show
  end

  private

  def fetch_voip_setting
    @voip_setting = Current.account.voip_setting || Current.account.build_voip_setting
  end

  def voip_setting_params
    params.require(:voip_setting).permit(
      :provider_name, :websocket_url, :sip_domain, :dial_strip_prefix, :whatsapp_route_enabled, :whatsapp_route_prefix
    )
  end
end
