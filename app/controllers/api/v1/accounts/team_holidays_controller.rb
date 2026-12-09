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

  private

  def holidays_scope
    TeamHoliday.where(account: Current.account)
  end

  def fetch_holiday
    @team_holiday = holidays_scope.find(params[:id])
  end

  def holiday_params
    params.require(:team_holiday).permit(:name, :team_id, :all_day, :date, :starts_at, :ends_at)
  end
end
