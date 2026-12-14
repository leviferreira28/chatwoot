# A supervisor moves conversations from the live monitor: to an agent, to a team's queue
# (the team's distribution picks the agent) or back to the queue they came from, which
# counts as a return in the "Devoluções" report.
class LiveMonitor::TransferService
  pattr_initialize [:conversations!, :target!, :moved_by!, { agent: nil, team: nil }]

  def perform
    inbox_ids = conversations.map { |conversation| move(conversation) }.compact.uniq
    inbox_ids.each { |inbox_id| AutoAssignment::AssignmentJob.enqueue_for_inbox(inbox_id) }
  end

  private

  # Returns the inbox whose queue has to be distributed again, if any
  def move(conversation)
    case target
    when 'agent'
      conversation.update!(assignee: agent)
      nil
    when 'team'
      conversation.update!(assignee: nil, team: team)
      conversation.inbox_id
    else
      return_to_queue(conversation)
    end
  end

  def return_to_queue(conversation)
    Conversations::ReturnToQueueService.new(
      conversation: conversation, reason: I18n.t('live_monitor.returned_reason'), returned_by: moved_by
    ).perform
    nil
  end
end
