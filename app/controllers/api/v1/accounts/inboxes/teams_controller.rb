# "Times do canal" (administrators): the teams that serve the channel, chosen when it is created
# and in its Agentes tab. Their members become the channel's agents (Inboxes::TeamAccessSync).
class Api::V1::Accounts::Inboxes::TeamsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def update
    inbox = Current.account.inboxes.find(params[:inbox_id])
    team_ids = params[:team_ids]
    return render json: { error: 'team_ids must be a list of ids' }, status: :unprocessable_entity unless list_of_ids?(team_ids)

    inbox.assign_teams(team_ids)
    render json: { inbox_id: inbox.id, team_ids: inbox.team_inboxes.pluck(:team_id) }
  end

  private

  def list_of_ids?(ids)
    ids.is_a?(Array) && ids.all?(Integer)
  end
end
