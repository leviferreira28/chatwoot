# Other Meta apps for the official WhatsApp and the accounts allowed to use each. Leaving
# the secret blank on edit keeps the saved one.
class SuperAdmin::MetaAppsController < SuperAdmin::ApplicationController
  def resource_params
    permitted = super
    permitted.delete(:app_secret) if action_name == 'update' && permitted[:app_secret].blank?
    permitted
  end
end
