class Api::V1::Accounts::PauseReasonsController < Api::V1::Accounts::BaseController
  before_action :check_authorization
  before_action :fetch_pause_reason, only: [:update]

  def index
    @pause_reasons = pause_reasons_scope.order(:name)
    @pause_reasons = @pause_reasons.active unless Current.account_user.administrator?
  end

  def create
    @pause_reason = pause_reasons_scope.create!(permitted_params)
  end

  def update
    @pause_reason.update!(permitted_params)
  end

  private

  def pause_reasons_scope
    PauseReason.where(account: Current.account)
  end

  def fetch_pause_reason
    @pause_reason = pause_reasons_scope.find(params[:id])
  end

  def permitted_params
    params.require(:pause_reason).permit(:name, :max_duration_minutes, :active)
  end
end
