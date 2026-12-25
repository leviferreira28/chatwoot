# Relatórios › Auditoria: the audited months, one month's results (overall, by team and by
# attendant, with each audited conversation) and the link to its reports' .zip. Administrators start a
# month by hand ("Auditar agora"), which starts it over when it was already audited.
class Api::V1::Accounts::QualityAudit::RunsController < Api::V1::Accounts::BaseController
  include QualityAuditFeature

  # Criteria without a reservation
  COMPLIANT = %w[CONFORME N/A].freeze

  before_action -> { check_authorization(:quality_audit) }
  before_action :fetch_run, only: [:show, :report]

  def index
    runs = Current.account.quality_audit_runs.latest_first.limit(24)
    render json: { payload: runs.map { |run| present_run(run) } }
  end

  def show
    items = @run.items.includes(:user, :team, :conversation).to_a
    render json: present_run(@run).merge(summary: ::QualityAudit::Summary.new(items).to_h, items: items.map { |item| present_item(item) })
  end

  def create
    period = ::QualityAudit::Period.parse(params[:month]) || ::QualityAudit::Period.previous
    run = ::QualityAudit::Start.new(account: Current.account, period: period).perform
    render json: present_run(run)
  rescue ::QualityAudit::Start::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def report
    return head :not_found unless @run.report.attached?

    render json: { url: rails_blob_url(@run.report, disposition: 'attachment') }
  end

  private

  def fetch_run
    @run = Current.account.quality_audit_runs.find(params[:id])
  end

  def present_run(run)
    run.slice(:id, :kind, :period_start, :period_end, :status, :items_count, :finished_at, :report_sent_at, :error)
       .merge(progress(run), average: run.items.done.average(:score)&.round(1)&.to_f, has_report: run.report.attached?)
  end

  def progress(run)
    counts = run.items.group(:status).count
    { done: counts['done'].to_i, failed: counts['failed'].to_i, pending: counts['pending'].to_i }
  end

  def present_item(item)
    item.slice(:id, :status, :classification, :critical, :audio_limited, :error)
        .merge(score: item.score&.to_f, conversation_id: item.conversation&.display_id, flagged: flagged(item),
               user: { id: item.user_id, name: item.user&.name }, team: { id: item.team_id, name: item.team&.name })
  end

  # The criteria with a reservation (partially or not compliant)
  def flagged(item)
    Array(item.result['criterios']).reject { |criterion| COMPLIANT.include?(criterion['classificacao']) }.pluck('criterio')
  end
end
