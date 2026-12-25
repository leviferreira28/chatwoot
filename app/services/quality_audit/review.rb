# Audits one conversation for one attendant: the transcript goes to the AI with the audit
# prompt (config/quality_audit/agents.md) and the company's rules; the AI classifies each
# criterion and the system works out the score (CONFORME 100, PARCIALMENTE 50, NAO 0, N/A out
# of the average) and the class. A critical failure makes it Critico whatever the average.
class QualityAudit::Review
  class Error < StandardError; end

  PROMPT_PATH = Rails.root.join('config/quality_audit/agents.md')
  POINTS = { 'CONFORME' => 100, 'PARCIALMENTE CONFORME' => 50, 'NAO CONFORME' => 0 }.freeze
  CLASSES = [[90, 'Excelente'], [70, 'Bom'], [50, 'Regular']].freeze

  pattr_initialize :item, :setting

  def perform
    transcript = QualityAudit::Transcript.new(conversation: item.conversation, user: item.user)
    answer = parse(QualityAudit::Completion.new(credential: setting.credential, model: setting.model_name_for_audit,
                                                system: system_prompt, prompt: transcript.text).perform)
    item.update!(status: 'done', error: nil, audio_limited: transcript.audio_limited?, **scored(answer))
  end

  def self.class_for(score)
    CLASSES.find { |minimum, _name| score >= minimum }&.last || 'Critico'
  end

  private

  def system_prompt
    rules = setting.company_rules.to_s.strip
    return File.read(PROMPT_PATH) if rules.empty?

    "#{File.read(PROMPT_PATH)}\n## REGRAS DA EMPRESA\n\nComplementam as regras acima. Em conflito, as regras de escopo, " \
      "de contexto e as falhas críticas acima prevalecem.\n\n#{rules}\n"
  end

  def parse(text)
    json = text[/\{.*\}/m]
    answer = json && JSON.parse(json)
    raise Error, I18n.t('quality_audit.errors.invalid_answer') unless answer.is_a?(Hash) && answer['criterios'].is_a?(Array)

    answer
  rescue JSON::ParserError
    raise Error, I18n.t('quality_audit.errors.invalid_answer')
  end

  def scored(answer)
    criteria = answer['criterios'].map { |criterion| normalized(criterion) }
    points = criteria.filter_map { |criterion| criterion['nota'] }
    raise Error, I18n.t('quality_audit.errors.no_criteria') if points.empty?

    score = (points.sum.to_f / points.size).round(1)
    critical = answer['falha_critica'] == true
    { score: score, critical: critical, classification: critical ? 'Critico' : self.class.class_for(score),
      result: result(answer, criteria, critical) }
  end

  def normalized(criterion)
    classification = classification_of(criterion['classificacao'])
    { 'criterio' => criterion['criterio'].to_s, 'classificacao' => classification, 'nota' => POINTS[classification],
      'justificativa' => criterion['justificativa'].to_s }
  end

  def classification_of(value)
    text = I18n.transliterate(value.to_s).upcase.strip.tr('-', ' ')
    return 'PARCIALMENTE CONFORME' if text.start_with?('PARCIAL')

    POINTS.key?(text) ? text : 'N/A'
  end

  def result(answer, criteria, critical)
    { 'criterios' => criteria, 'falha_critica_descricao' => critical ? answer['falha_critica_descricao'].to_s : '',
      'pontos_fortes' => Array(answer['pontos_fortes']).map(&:to_s), 'pontos_melhoria' => Array(answer['pontos_melhoria']).map(&:to_s),
      'observacoes_adicionais' => answer['observacoes_adicionais'].to_s, 'recomendacao_acao' => answer['recomendacao_acao'].to_s }
  end
end
