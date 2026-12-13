# "Devolver" / "Retornar à fila" / "Deixar pendente": the conversation leaves the agent and
# waits in the queue (Espera) of the team it first came to, where distribution picks the next
# agent. A conversation taken from an agent needs a reason and goes to the "Devoluções"
# report; distribution won't hand it back to that agent the same day.
class Conversations::ReturnToQueueService
  pattr_initialize [:conversation!, { reason: nil, returned_by: nil }]

  def perform
    previous_assignee_id = conversation.assignee_id
    Conversation.transaction do
      conversation.update!(assignee: nil, team: conversation.origin_team, status: :open)
      record_return(previous_assignee_id) if previous_assignee_id
    end
    AutoAssignment::AssignmentJob.enqueue_for_inbox(conversation.inbox_id)
    conversation
  end

  private

  def record_return(previous_assignee_id)
    ConversationReturn.record!(
      conversation: conversation, user_id: previous_assignee_id, kind: 'manual', reason: reason, returned_by: returned_by
    )
  end
end
