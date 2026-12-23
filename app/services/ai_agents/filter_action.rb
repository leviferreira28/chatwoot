# What a message filter does with a caught message: nothing (ignore), resolve the
# conversation (close), a fixed reply (reply), hand over to people (handoff) or forget the
# conversation so the next message starts over (reset, a test command).
class AiAgents::FilterAction
  pattr_initialize [:conversation!, :session!, :agent!, :filter!]

  def perform
    case filter.filter_action
    when 'close' then AiAgents::DeliveryJob.resolve(conversation, nil, agent.id)
    when 'reply' then outbox.post(filter.reply_text)
    when 'handoff' then hand_over
    when 'reset' then reset
    end
  end

  private

  def hand_over
    outbox.note(I18n.t('ai_agents.engine.filter_handoff', pattern: filter.pattern.presence || filter.match_type))
    session.stop!
    conversation.update!(status: :open)
  end

  def reset
    session.state.reset!
    outbox.note(I18n.t('ai_agents.engine.reset_note'))
  end

  def outbox
    @outbox ||= AiAgents::Outbox.new(conversation: conversation, agent: agent)
  end
end
