# All Administrate controllers inherit from this
# `Administrate::ApplicationController`, making it the ideal place to put
# authentication logic or other before_actions.
#
# If you want to add pagination or other controller-level concerns,
# you're free to overwrite the RESTful controller actions.
class SuperAdmin::ApplicationController < Administrate::ApplicationController
  include ActionView::Helpers::TagHelper
  include ActionView::Context

  helper SuperAdmin::NavigationHelper, SuperAdmin::SettingsNavigationHelper, SuperAdmin::CommandBarHelper, SuperAdmin::UiHelper
  helper_method :render_vue_component
  # authenticiation done via devise : SuperAdmin Model
  before_action :authenticate_super_admin!
  # KzNet: the panel speaks the super admin's language, as the agent dashboard does
  around_action :use_panel_locale

  # Override this value to specify the number of elements to display at a time
  # on index pages. Defaults to 20.
  # def records_per_page
  #   params[:per_page] || 20
  # end

  def order
    @order ||= Administrate::Order.new(
      params.fetch(resource_name, {}).fetch(:order, 'id'),
      params.fetch(resource_name, {}).fetch(:direction, 'desc')
    )
  end

  private

  # The language picked in the profile, otherwise the one of their account, otherwise the installation's
  def use_panel_locale(&)
    available = I18n.available_locales.map(&:to_s)
    locale = panel_locale_candidates.find { |candidate| available.include?(candidate.to_s) }
    I18n.with_locale(locale || I18n.default_locale, &)
  end

  def panel_locale_candidates
    return [ENV.fetch('DEFAULT_LOCALE', nil)] if current_super_admin.nil?

    [current_super_admin.ui_settings&.dig('locale'), current_super_admin.accounts.first&.locale, ENV.fetch('DEFAULT_LOCALE', nil)]
  end

  def render_vue_component(component_name, props = {})
    html_options = {
      id: 'app',
      data: {
        component_name: component_name,
        props: props.to_json
      }
    }
    content_tag(:div, '', html_options)
  end

  def invalid_action_perfomed
    # rubocop:disable Rails/I18nLocaleTexts
    flash[:error] = 'Invalid action performed'
    # rubocop:enable Rails/I18nLocaleTexts
    redirect_back(fallback_location: root_path)
  end
end
