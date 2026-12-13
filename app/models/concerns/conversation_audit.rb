# Sensitive things a person does in a conversation go to the audit (Auditoria): taking it,
# transferring it to someone or another team, closing, reopening and handing it to the bot.
# Returns to the queue are audited by ConversationReturn; what the system does is left out.
module ConversationAudit
  extend ActiveSupport::Concern

  included do
    after_update_commit :audit_agent_actions, if: -> { Current.user.is_a?(User) }
  end

  def audit_action!(action, details = {})
    AuditEntry.record!(action: action, screen: 'conversation', details: details,
                       target: { record: self, label: "##{display_id} #{contact&.name}", account_id: account_id })
  end

  private

  def audit_agent_actions
    audit_assignee_change if saved_change_to_assignee_id? && assignee_id.present?
    audit_action!('transfer_team', 'team' => saved_change_to_team_id.map { |id| Team.find_by(id: id)&.name }) if audit_team_change?
    audit_status_change if saved_change_to_status?
  end

  def audit_assignee_change
    names = saved_change_to_assignee_id.map { |id| User.find_by(id: id)&.available_name }
    audit_action!(assignee_id == Current.user.id ? 'take' : 'transfer', 'assignee' => names)
  end

  # Returning to the queue moves the team back too; that return is audited on its own
  def audit_team_change?
    saved_change_to_team_id? && !(saved_change_to_assignee_id? && assignee_id.nil?)
  end

  def audit_status_change
    action = { 'resolved' => 'resolve', 'pending' => 'hand_to_bot' }[status]
    action ||= 'reopen' if open? && saved_change_to_status.first == 'resolved'
    audit_action!(action, 'status' => saved_change_to_status) if action
  end
end
