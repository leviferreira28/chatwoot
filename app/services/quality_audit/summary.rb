# The figures of a set of audited conversations (the whole run, one team or one attendant):
# average score, classes, critical cases, the attendants' ranking and how each criterion went.
# The failed audits stay out of the averages and are only counted.
class QualityAudit::Summary
  CLASSES = %w[Excelente Bom Regular Critico].freeze

  def initialize(items)
    @items = items.to_a
    @done = @items.select { |item| item.status == 'done' }
  end

  def to_h
    { audited: @done.size, failed: @items.count { |item| item.status == 'failed' },
      pending: @items.count { |item| item.status == 'pending' }, audio_limited: @done.count(&:audio_limited),
      average: average(@done), distribution: distribution, criticals: criticals, ranking: ranking,
      teams: teams, criteria: criteria, top_failures: top_failures }
  end

  private

  def average(items)
    items.empty? ? nil : (items.sum(&:score) / items.size).round(1).to_f
  end

  def critical?(item)
    item.critical || item.classification == 'Critico'
  end

  def distribution
    CLASSES.index_with { |name| @done.count { |item| item.classification == name } }
  end

  def criticals
    @done.select { |item| critical?(item) }.sort_by(&:score).map do |item|
      { id: item.id, conversation_id: item.conversation&.display_id, agent: item.user&.name, team: team_name(item),
        score: item.score.to_f, critical: item.critical, reason: reason(item) }
    end
  end

  def reason(item)
    item.result['falha_critica_descricao'].presence || item.result['recomendacao_acao'].presence ||
      item.result['observacoes_adicionais'].to_s
  end

  # Chatwoot keeps team names in lower case
  def team_name(item)
    item.team&.name&.titleize
  end

  def ranking
    rows = @done.group_by(&:user_id).map do |user_id, list|
      { user_id: user_id, name: list.first.user&.name, average: average(list), audited: list.size,
        total_in_period: list.first.total_in_period, criticals: list.count { |item| critical?(item) },
        audio_limited: list.count(&:audio_limited) }
    end
    rows.sort_by { |row| row[:average] }
  end

  def teams
    rows = @done.group_by(&:team_id).map do |team_id, list|
      { team_id: team_id, name: team_name(list.first), average: average(list), audited: list.size,
        agents: list.map(&:user_id).uniq.size, criticals: list.count { |item| critical?(item) } }
    end
    rows.sort_by { |row| row[:average] }
  end

  def criteria
    rows = tally.values.map { |row| row.merge(rate: rate(row)) }
    rows.sort_by { |row| row[:rate] || 101 }
  end

  def rate(row)
    rated = row[:conforme] + row[:parcial] + row[:nao_conforme]
    return if rated.zero?

    (((row[:conforme] * 100) + (row[:parcial] * 50)).to_f / rated).round
  end

  def tally
    keys = { 'CONFORME' => :conforme, 'PARCIALMENTE CONFORME' => :parcial, 'NAO CONFORME' => :nao_conforme }
    @done.each_with_object({}) do |item, rows|
      Array(item.result['criterios']).each do |criterion|
        row = rows[criterion['criterio']] ||= { name: criterion['criterio'], conforme: 0, parcial: 0, nao_conforme: 0, na: 0 }
        row[keys.fetch(criterion['classificacao'], :na)] += 1
      end
    end
  end

  def top_failures
    criteria.map { |row| { name: row[:name], count: row[:parcial] + row[:nao_conforme] } }
            .select { |row| row[:count].positive? }.sort_by { |row| -row[:count] }.first(5)
  end
end
