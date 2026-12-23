# The text an AI agent sends to pick a stopped conversation up again (AiAgents::Followup),
# written by the agent's own models in order (main, then fallbacks) with the reactivation
# prompt of the n8n follow-up flow (config/agent_templates/followup.md). nil when every
# model fails.
class AiAgents::FollowupMessage
  PROMPT = Rails.root.join('config/agent_templates/followup.md')
  KINDS = { 1 => 'primeira_tentativa', 2 => 'segunda_tentativa', 3 => 'encerramento' }.freeze
  MAX_LENGTH = 600

  pattr_initialize [:conversation!, :agent!, :step!]

  def perform
    agent.attempts.each do |credential, model|
      text = ask(credential, model)
      return text.first(MAX_LENGTH) if text.present?
    rescue Credentials::ChatCompletion::Error => e
      Rails.logger.warn("AI follow-up of conversation #{conversation.id}: #{model} failed: #{e.message.truncate(200)}")
    end
    nil
  end

  private

  def ask(credential, model)
    client = Assistant::LlmClient.new(credential: credential, model: model, reasoning_effort: agent.reasoning_effort)
    answer = client.chat(system: PROMPT.read, messages: transcript + [{ role: 'user', content: request }], tools: [])
    answer[:text].to_s.strip.delete_prefix('"').delete_suffix('"').strip
  end

  def transcript
    AiAgents::TurnInput.new(conversation: conversation, session: AiAgents::Session.new(conversation), agent: agent).transcript
  end

  def request
    [
      "# Retomada\n#{KINDS.fetch(step)}",
      "# Agente\n#{agent.name}",
      "# Nome do cliente\n#{AiAgents::ContactName.first_name(conversation.contact&.name).presence || 'cliente'}",
      "# Data e Horário atual\n#{AiAgents::TurnInput.now_text}"
    ].join("\n\n")
  end
end
