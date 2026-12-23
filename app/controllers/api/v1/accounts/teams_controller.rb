class Api::V1::Accounts::TeamsController < Api::V1::Accounts::BaseController
  before_action :fetch_team, only: [:show, :update, :destroy]
  before_action :check_authorization
  before_action :validate_inbox_ids, only: [:create, :update]

  def index
    @teams = Current.account.teams.includes(:team_inboxes)
  end

  def show; end

  def create
    @team = Current.account.teams.new(team_params)
    ActiveRecord::Base.transaction do
      @team.save!
      assign_channels
    end
  end

  def update
    ActiveRecord::Base.transaction do
      @team.update!(team_params)
      assign_channels
    end
  end

  def destroy
    @team.destroy!
    head :ok
  end

  private

  def fetch_team
    @team = Current.account.teams.find(params[:id])
  end

  # "Canais do time", sent only by the team's form
  def assign_channels
    inbox_ids = params.dig(:team, :inbox_ids)
    return if inbox_ids.nil?

    @team.assign_inboxes(inbox_ids)
    @team.team_inboxes.reset
  end

  def validate_inbox_ids
    inbox_ids = params.dig(:team, :inbox_ids)
    return if inbox_ids.nil? || (inbox_ids.is_a?(Array) && inbox_ids.all?(Integer))

    render_could_not_create_error('inbox_ids must be a list of ids')
  end

  def team_params
    params.require(:team).permit(
      :name, :description, :allow_auto_assign, :icon, :icon_color,
      :business_hours_enabled, :business_hours_timezone, :out_of_office_message,
      business_hours: [:day_of_week, :closed, :open, :close],
      distribution_config: AssignmentRules::KEYS
    )
  end
end
