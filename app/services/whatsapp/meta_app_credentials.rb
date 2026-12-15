# The Meta app a Graph API client speaks for: another app (MetaApp, in @meta_app) or the
# installation's own WHATSAPP_APP_* settings
module Whatsapp::MetaAppCredentials
  private

  def app_id
    @meta_app ? @meta_app.app_id : GlobalConfigService.load('WHATSAPP_APP_ID', '')
  end

  def app_secret
    @meta_app ? @meta_app.app_secret : GlobalConfigService.load('WHATSAPP_APP_SECRET', '')
  end
end
