class AutoAssignment::ResponseTimeoutJob < ApplicationJob
  queue_as :default

  def perform(conversation_id:, agent_id:, assigned_at:)
    conversation = Conversation.find_by(id: conversation_id)
    return unless conversation

    AutoAssignment::ResponseTimeout.new(conversation: conversation).release_if_not_started(agent_id: agent_id, assigned_at: assigned_at)
  end
end
