# Period, paging and access of the audit screens: administrators and the permission groups
# that may see the audit ("Ver auditoria"), up to MAX_RANGE per
# query, PER_PAGE rows a page and up to EXPORT_LIMIT rows for the CSV export
module AuditReportParams
  extend ActiveSupport::Concern

  MAX_RANGE = 366.days
  DEFAULT_RANGE = 7.days
  PER_PAGE = 50
  EXPORT_LIMIT = 5000

  included do
    before_action :check_audit_access
    before_action :validate_report_range
  end

  private

  def check_audit_access
    raise Pundit::NotAuthorizedError unless Current.account_user&.kz_allowed?('view_audit')
  end

  def render_page(scope)
    limit = params[:export].present? ? EXPORT_LIMIT : PER_PAGE
    page = [params[:page].to_i, 1].max
    rows = scope.order(created_at: :desc, id: :desc).offset((page - 1) * limit).limit(limit + 1).to_a
    render json: { payload: rows.first(limit).map { |row| present(row) }, meta: { page: page, has_more: rows.size > limit } }
  end

  def report_since
    @report_since ||= params[:since].present? ? Time.zone.at(params[:since].to_i) : DEFAULT_RANGE.ago
  end

  def report_until
    @report_until ||= params[:until].present? ? Time.zone.at(params[:until].to_i) : Time.current
  end

  def validate_report_range
    return if report_since <= report_until && report_until - report_since <= MAX_RANGE

    render_could_not_create_error(I18n.t('audit.invalid_range'))
  end
end
