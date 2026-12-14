# Starts a conversation from a phone number typed by the agent
class Api::V1::Accounts::QuickConversationsController < Api::V1::Accounts::BaseController
  def create
    return render_could_not_create_error(I18n.t('conversations.quick_start.team_required')) if team_missing?

    service = ConversationTools::QuickStartService.new(**quick_start_options)
    conversation = service.perform
    render json: { id: conversation.display_id, phone_number: service.e164 }
  rescue ConversationTools::TakenError => e
    render json: taken_payload(e), status: :conflict
  end

  private

  def quick_start_options
    {
      account: Current.account, inbox: Current.account.inboxes.find(params.require(:inbox_id)), user: Current.user,
      phone: params.require(:phone_number), name: params[:name], team: team, message: params[:message],
      status: params[:status].presence || 'open', keep_number: keep_number?
    }
  end

  def keep_number?
    ActiveModel::Type::Boolean.new.cast(params[:keep_number]) || false
  end

  # Agents start conversations only in their own teams; administrators in any
  def available_teams
    Current.account_user.administrator? ? Current.account.teams : Current.account.teams.where(id: Current.user.teams.select(:id))
  end

  # The conversation goes to a team's queue whenever the agent has a team to choose
  def team_missing?
    params[:team_id].blank? && available_teams.exists?
  end

  def team
    return if params[:team_id].blank?

    available_teams.find(params[:team_id])
  end

  def taken_payload(error)
    assignee = error.conversation.assignee
    { error: error.message, conversation_id: error.conversation.display_id, assignee: { id: assignee.id, name: assignee.available_name } }
  end
end
