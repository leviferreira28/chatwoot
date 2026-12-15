# An agent who just became available (opened the dashboard, went back online, ended a
# pause) gets the conversations waiting in the queue right away, as in Opa! Suite, instead
# of on the next periodic run (every 30 minutes).
class AutoAssignment::AgentAvailableTrigger
  pattr_initialize [:account_id!, :user_id!]

  def perform
    # Each team turns its own distribution on or off: AssignmentService checks per conversation
    Inbox.where(account_id: account_id)
         .joins(:inbox_members).where(inbox_members: { user_id: user_id })
         .pluck(:id)
         .each { |inbox_id| AutoAssignment::AssignmentJob.enqueue_for_inbox(inbox_id) }
  end
end
