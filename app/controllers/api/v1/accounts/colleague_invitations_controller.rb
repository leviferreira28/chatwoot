# The invitations an agent received ("Convidar colega"): those still waiting, to show again
# after a reload, and the answer, accept (joining the conversation) or decline.
class Api::V1::Accounts::ColleagueInvitationsController < Api::V1::Accounts::BaseController
  before_action :fetch_invitation, only: [:accept, :decline]

  def index
    invitations = Current.account.colleague_invitations.pending.where(invitee: Current.user, expires_at: Time.current..)
                         .includes(:inviter, :invitee, conversation: :contact).order(:created_at)
    render json: { payload: invitations.map(&:push_data) }
  end

  def accept
    @invitation.accept!
    render json: @invitation.push_data
  end

  def decline
    @invitation.decline!
    render json: @invitation.push_data
  end

  private

  def fetch_invitation
    @invitation = Current.account.colleague_invitations.pending.find_by!(id: params[:id], invitee: Current.user)
  end
end
