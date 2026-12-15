class Api::V1::Accounts::TeamMembersController < Api::V1::Accounts::BaseController
  before_action :fetch_team
  before_action :check_authorization
  before_action :validate_member_id_params, only: [:create, :update, :destroy]

  def index
    @team_members = @team.team_members.includes(:user)
  end

  def create
    ActiveRecord::Base.transaction do
      @team_members = @team.add_members(members_to_be_added_ids)
    end
  end

  def update
    ActiveRecord::Base.transaction do
      @team.add_members(members_to_be_added_ids)
      @team.remove_members(members_to_be_removed_ids)
      update_distribution_settings
    end
    @team_members = @team.members
    render action: 'create'
  end

  def destroy
    ActiveRecord::Base.transaction do
      @team.remove_members(params[:user_ids])
    end
    head :ok
  end

  private

  # Per agent: takes part in the automatic distribution or not, the weight for "por peso",
  # and their own simultaneous limit (blank uses the team's). Following the team on the
  # monitor comes from the agent's permission group ("Monitorar setor").
  def update_distribution_settings
    distribution_settings_params.each do |setting|
      @team.team_members.find_by!(user_id: setting[:user_id])
           .update!(setting.slice(:receives_auto_assignment, :distribution_weight, :assignment_limit))
    end
  end

  def distribution_settings_params
    Array(params[:members]).map do |setting|
      setting.permit(:user_id, :receives_auto_assignment, :distribution_weight, :assignment_limit)
    end
  end

  def members_to_be_added_ids
    params[:user_ids] - current_members_ids
  end

  def members_to_be_removed_ids
    current_members_ids - params[:user_ids]
  end

  def current_members_ids
    @current_members_ids ||= @team.members.pluck(:id)
  end

  def fetch_team
    @team = Current.account.teams.find(params[:team_id])
  end

  def validate_member_id_params
    invalid_ids = params[:user_ids].map(&:to_i) - @team.account.user_ids

    render json: { error: 'Invalid User IDs' }, status: :unauthorized and return if invalid_ids.present?
  end
end
