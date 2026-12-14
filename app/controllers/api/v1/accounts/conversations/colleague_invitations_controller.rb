# "Convidar colega" from a conversation: the invitations still waiting, inviting colleagues
# and cancelling an invitation (by who invited, or an administrator).
class Api::V1::Accounts::Conversations::ColleagueInvitationsController < Api::V1::Accounts::Conversations::BaseController
  MAX_INVITEES = 20

  def index
    render json: { payload: pending_invitations.map(&:push_data) }
  end

  def create
    return render_could_not_create_error(I18n.t('colleague_invitations.errors.no_colleague')) if invitees.empty?

    invitees.each { |user| @conversation.colleague_invitations.create!(inviter: Current.user, invitee: user) }
    render json: { payload: pending_invitations.map(&:push_data) }
  end

  def destroy
    invitation = @conversation.colleague_invitations.pending.find(params[:id])
    return head :forbidden unless invitation.inviter_id == Current.user.id || Current.account_user.administrator?

    invitation.cancel!
    head :ok
  end

  private

  def pending_invitations
    @conversation.colleague_invitations.pending.includes(:inviter, :invitee, conversation: :contact).order(:created_at)
  end

  # Colleagues of the account, not yet in the conversation (assignee, participant) nor invited
  def invitees
    @invitees ||= Current.account.users.where(id: Array(params[:user_ids]).first(MAX_INVITEES))
                         .where.not(id: unavailable_user_ids)
  end

  def unavailable_user_ids
    [Current.user.id, @conversation.assignee_id].compact +
      @conversation.conversation_participants.pluck(:user_id) +
      @conversation.colleague_invitations.pending.pluck(:invitee_id)
  end
end
