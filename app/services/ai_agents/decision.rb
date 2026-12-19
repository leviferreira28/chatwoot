# The AI's answer in the JSON format of the system block, read with tolerance: code fences
# and text around the JSON are dropped, an unknown action becomes "responder" and plain text
# with no JSON is sent as it is.
class AiAgents::Decision
  ACTIONS = %w[responder aguardar transferir escalar encerrar].freeze

  attr_reader :action, :reply, :new_agent, :reason, :service_reason

  def self.parse(text)
    new(read_json(text.to_s) || { 'acao' => 'responder', 'resposta' => text.to_s.strip })
  end

  def self.read_json(text)
    start = text.index('{')
    finish = text.rindex('}')
    return if start.nil? || finish.nil? || finish < start

    parsed = JSON.parse(text[start..finish])
    parsed.is_a?(Hash) ? parsed : nil
  rescue JSON::ParserError
    nil
  end

  def initialize(fields)
    @action = ACTIONS.include?(fields['acao']) ? fields['acao'] : 'responder'
    @reply = fields['resposta'].to_s.strip
    @new_agent = fields['novo_agente'].to_s.strip
    @reason = fields['motivo'].to_s.strip
    @service_reason = fields['motivo_atendimento'].to_s.strip
  end
end
