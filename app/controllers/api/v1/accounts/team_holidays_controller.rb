class Api::V1::Accounts::TeamHolidaysController < Api::V1::Accounts::BaseController
  # Past holidays stay listed for a while so admins can check what was applied
  PAST_HOLIDAYS_WINDOW = 30.days

  before_action :check_authorization
  before_action :fetch_holiday, only: [:update, :destroy]

  def index
    recent = PAST_HOLIDAYS_WINDOW.ago
    @team_holidays = holidays_scope.where(date: recent.to_date..)
                                   .or(holidays_scope.where(ends_at: recent..))
                                   .includes(:team)
                                   .sort_by { |holiday| holiday.date || holiday.starts_at.to_date }
  end

  def create
    @team_holiday = holidays_scope.create!(holiday_params)
    render :show
  end

  def update
    @team_holiday.update!(holiday_params)
    render :show
  end

  def destroy
    @team_holiday.destroy!
    head :ok
  end

  # Turns the automatic national holidays on (fills this year and the next) or off (removes
  # the upcoming automatic ones)
  def national
    enabled = ActiveModel::Type::Boolean.new.cast(params.require(:enabled))
    Current.account.update!(auto_national_holidays: enabled, national_holidays_years: [])
    enabled ? Holidays::NationalFillService.new(account: Current.account).perform : remove_upcoming_automatic
    index
    render :index
  end

  # Cities of a state, for a municipal holiday; empty when IBGE can't be reached
  def cities
    state = params.require(:state).to_s.upcase
    return render_could_not_create_error(I18n.t('teams.errors.holiday_state')) unless TeamHoliday::STATES.include?(state)

    render json: { payload: Holidays::IbgeCities.for(state) || [] }
  end

  private

  def holidays_scope
    TeamHoliday.where(account: Current.account)
  end

  def fetch_holiday
    @team_holiday = holidays_scope.find(params[:id])
  end

  def holiday_params
    params.require(:team_holiday).permit(:name, :team_id, :all_day, :date, :starts_at, :ends_at, :holiday_scope, :state, :city,
                                         :hours_mode, :open_time, :close_time)
  end

  def remove_upcoming_automatic
    holidays_scope.where(automatic: true, date: Date.current..).destroy_all
  end
end
