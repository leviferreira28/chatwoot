# The installation's Evolution Go server, managed from the dashboard by super admins only.
class Api::V1::EvolutionGoSettingsController < Api::BaseController
  before_action :ensure_super_admin
  before_action :fetch_setting

  def show; end

  def update
    attributes = setting_params
    # The form never shows the saved key, so a blank one keeps it
    attributes = attributes.except(:api_key) if attributes[:api_key].blank? && @setting.persisted?
    @setting.update!(attributes)
    render :show
  end

  # Lists the instances with the server key, which proves both the address and the key
  def test
    instances = Array(EvolutionGo::Client.new.list_instances['data'])
    render json: { message: I18n.t('evolution_go.test.success', count: instances.size) }
  rescue EvolutionGo::Client::Error => e
    render_could_not_create_error(I18n.t('evolution_go.test.failed', error: e.message.truncate(200)))
  end

  private

  def ensure_super_admin
    head :unauthorized unless Current.user.is_a?(SuperAdmin)
  end

  def fetch_setting
    @setting = EvolutionGoSetting.first || EvolutionGoSetting.new
  end

  def setting_params
    params.require(:evolution_go_setting).permit(:base_url, :api_key)
  end
end
