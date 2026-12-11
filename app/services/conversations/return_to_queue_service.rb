# "Retornar à fila" / "Deixar pendente": the conversation leaves the agent and waits in the
# queue (Espera) of the team it first came to, where distribution picks the next agent.
class Conversations::ReturnToQueueService
  pattr_initialize [:conversation!]

  def perform
    conversation.update!(assignee: nil, team: conversation.origin_team, status: :open)
    conversation
  end
end
