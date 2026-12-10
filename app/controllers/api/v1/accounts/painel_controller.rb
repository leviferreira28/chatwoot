# Dashboard and home page numbers in the style of ZPRO
class Api::V1::Accounts::PainelController < Api::V1::Accounts::BaseController
  MAX_RANGE = 92.days

  before_action :validate_range, only: [:show]

  def show
    render json: Painel::MetricsBuilder.new(account: Current.account, user: Current.user, range: range, time_zone: time_zone).perform
  end

  def home
    render json: Painel::HomeBuilder.new(account: Current.account, user: Current.user, time_zone: time_zone).perform
  end

  private

  def time_zone
    ActiveSupport::TimeZone[params[:timezone].to_s] || Time.zone
  end

  def range
    @range ||= Time.zone.at(params.require(:since).to_i)...Time.zone.at(params.require(:until).to_i)
  end

  def validate_range
    return if range.begin < range.end && range.end - range.begin <= MAX_RANGE

    render_could_not_create_error(I18n.t('painel.errors.invalid_range'))
  end
end
