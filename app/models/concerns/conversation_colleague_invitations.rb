# "Convidar colega": the invitations of a conversation. Resolving it cancels the ones still
# waiting, since there is nothing left to join. Colleagues who accepted are kept in
# additional_attributes['invited_agent_ids'] while they remain participants: the conversation
# is in their Andamento tab, marked as guest, even with no access to its inbox.
module ConversationColleagueInvitations
  extend ActiveSupport::Concern

  included do
    has_many :colleague_invitations, dependent: :destroy_async
    after_update_commit :cancel_pending_invitations, if: -> { saved_change_to_status? && resolved? }
  end

  class_methods do
    # Conversations the user joined by accepting an invitation and still takes part in
    def invited_for(user)
      accepted = ColleagueInvitation.accepted.where(invitee_id: user.id).select(:conversation_id)
      where(id: ConversationParticipant.where(user_id: user.id, conversation_id: accepted).select(:conversation_id))
    end
  end

  # Invited and not answered yet, and not the agent in charge: they wait to take part
  def pending_invitation_for?(user)
    assignee_id != user.id && colleague_invitations.pending.exists?(invitee_id: user.id)
  end

  def invited_agent_ids
    Array(additional_attributes&.dig('invited_agent_ids'))
  end

  def add_invited_agent!(user_id)
    return if invited_agent_ids.include?(user_id)

    update!(additional_attributes: (additional_attributes || {}).merge('invited_agent_ids' => invited_agent_ids + [user_id]))
  end

  def remove_invited_agent!(user_id)
    return unless invited_agent_ids.include?(user_id)

    update!(additional_attributes: additional_attributes.merge('invited_agent_ids' => invited_agent_ids - [user_id]))
  end

  private

  def cancel_pending_invitations
    colleague_invitations.pending.find_each(&:cancel!)
  end
end
