# "Convidar colega": the invitations of a conversation. Resolving it cancels the ones still
# waiting, since there is nothing left to join.
module ConversationColleagueInvitations
  extend ActiveSupport::Concern

  included do
    has_many :colleague_invitations, dependent: :destroy_async
    after_update_commit :cancel_pending_invitations, if: -> { saved_change_to_status? && resolved? }
  end

  private

  def cancel_pending_invitations
    colleague_invitations.pending.find_each(&:cancel!)
  end
end
