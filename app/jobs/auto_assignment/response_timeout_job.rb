# The activity messages it writes go in the account's language, as a job has no request locale
class AutoAssignment::ResponseTimeoutJob < ApplicationJob
  queue_as :default

  def perform(conversation_id:, agent_id:, assigned_at:)
    conversation = Conversation.find_by(id: conversation_id)
    return unless conversation

    I18n.with_locale(conversation.account.locale) do
      AutoAssignment::ResponseTimeout.new(conversation: conversation).release_if_not_started(agent_id: agent_id, assigned_at: assigned_at)
    end
  end
end
