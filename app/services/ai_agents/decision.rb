# The AI's answer in the JSON format of the system block, read as the n8n flows did
# ("normaliza_saida_agente"): every JSON object with an "acao" is found, even inside code
# fences, text or an "output" wrapper, and the best one is used when there are several
# (a reply with text first). Plain text with no JSON is sent as it is (a JSON-encoded string is
# decoded first). An unknown action becomes "responder", and an answer too long to be real
# is anomalous: a person takes over.
class AiAgents::Decision
  ACTIONS = %w[responder aguardar transferir escalar encerrar].freeze
  # Best first when the model answers with more than one JSON
  PRIORITY = [%w[responder text], %w[aguardar text], %w[transferir any], %w[escalar any], %w[encerrar any], %w[aguardar any]].freeze
  MAX_REPLY_CHARS = 6000
  DEFAULT_REPLY = 'Certo. Pode me explicar melhor como posso ajudar?'.freeze

  attr_reader :action, :reply, :new_agent, :reason, :service_reason, :json_count
  # Only on "encerrar": the HubSoft record's opening and closing, written by the agent itself
  attr_reader :record_opening, :record_closing

  def self.parse(text)
    objects = AiAgents::Decision::JsonScanner.new(text.to_s).objects
    return new(best(objects), objects.size) if objects.any?

    new({ 'acao' => 'responder', 'resposta' => plain_text(text.to_s), 'motivo' => 'saida_nao_json' }, 0)
  end

  def self.best(objects)
    PRIORITY.each do |action, need|
      found = objects.find { |object| object['acao'].to_s.strip == action && (need == 'any' || object['resposta'].to_s.strip.present?) }
      return found if found
    end
    objects.first
  end

  # '"Boa tarde...\n\nSobre planos..."' comes back as the text inside the quotes
  def self.plain_text(text)
    raw = text.strip
    return raw unless raw.length > 1 && raw.start_with?('"') && raw.end_with?('"')

    decoded = JSON.parse(raw)
    decoded.is_a?(String) ? decoded : raw
  rescue JSON::ParserError
    raw
  end

  def initialize(fields, json_count = 1)
    action = fields['acao'].to_s.strip.downcase
    @action = ACTIONS.include?(action) ? action : 'responder'
    @reply = fields['resposta'].to_s.strip
    @reply = DEFAULT_REPLY if @action == 'responder' && @reply.empty?
    @new_agent = fields['novo_agente'].to_s.strip.downcase
    @reason = fields['motivo'].to_s.strip.presence || 'fluxo_ativo'
    @service_reason = fields['motivo_atendimento'].to_s.strip
    read_record(fields)
    @json_count = json_count
  end

  def anomalous?
    reply.length > MAX_REPLY_CHARS
  end

  private

  def read_record(fields)
    @record_opening = fields['registro_abertura'].to_s.strip
    @record_closing = fields['registro_fechamento'].to_s.strip
  end
end
