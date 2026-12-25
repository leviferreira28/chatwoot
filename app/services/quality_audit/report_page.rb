# What a report PDF shows (QualityAudit::Report): a team's management page or an attendant's
# feedback page, with the helpers the templates (app/views/quality_audit) use for colors, bars
# and dates. LibreOffice lays out the HTML, so the templates use tables, not flexbox.
class QualityAudit::ReportPage
  COLORS = { 'Excelente' => '#1d7a46', 'Bom' => '#2f6fb3', 'Regular' => '#b7791f', 'Critico' => '#b42318' }.freeze
  CLASS_LABELS = { 'Critico' => 'Crítico' }.freeze
  GREEN = '#008000'.freeze

  attr_reader :run, :title, :items, :summary

  def initialize(run:, title:, items:)
    @run = run
    @title = title
    @items = items
    @summary = QualityAudit::Summary.new(items).to_h
  end

  def company
    run.account.name
  end

  def period
    "#{I18n.l(run.period_start, format: '%d/%m/%Y')} a #{I18n.l(run.period_end, format: '%d/%m/%Y')}"
  end

  def generated_at
    Time.current.in_time_zone(QualityAudit::Period::TIME_ZONE).strftime('%d/%m/%Y %H:%M')
  end

  def class_of(score)
    score.nil? ? nil : QualityAudit::Review.class_for(score)
  end

  def class_label(name)
    name.nil? ? '—' : CLASS_LABELS.fetch(name, name)
  end

  def color(name)
    COLORS.fetch(name, '#555555')
  end

  def score_color(score)
    color(class_of(score))
  end

  def rate_color(rate)
    rate.nil? ? '#666666' : score_color(rate)
  end

  # Audited conversations, critical ones first, then the lowest scores
  def detail
    items.select { |item| item.status == 'done' }.sort_by { |item| [item.critical ? 0 : 1, item.score] }
  end

  def date_of(item)
    item.conversation&.last_message_at&.in_time_zone(QualityAudit::Period::TIME_ZONE)&.strftime('%d/%m')
  end

  def flagged(item)
    criteria = Array(item.result['criterios'])
    ['NAO CONFORME', 'PARCIALMENTE CONFORME'].flat_map { |name| criteria.select { |criterion| criterion['classificacao'] == name } }
  end

  def teams_of_agent
    items.filter_map { |item| item.team&.name&.titleize }.uniq.join(', ')
  end
end
