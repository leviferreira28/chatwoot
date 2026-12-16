# "Relatórios › Meta": messages of the official WhatsApp inboxes by the way they went out
# (linked session or official API), Meta's estimated cost and the hybrid mode's saving
class Api::V1::Accounts::MetaReportsController < Api::V1::Accounts::BaseController
  MAX_REPORT_RANGE = 92.days
  DEFAULT_REPORT_RANGE = 30.days

  before_action -> { check_authorization(:meta_report) }
  before_action :validate_report_range

  def show
    render json: MetaReports::UsageBuilder.new(
      account: Current.account, since: report_since, until: report_until,
      inbox_id: params[:inbox_id].presence, time_zone: Current.account.reporting_timezone.presence || Time.zone.name
    ).perform
  end

  private

  def report_since
    @report_since ||= params[:since].present? ? Time.zone.at(params[:since].to_i) : DEFAULT_REPORT_RANGE.ago
  end

  def report_until
    @report_until ||= params[:until].present? ? Time.zone.at(params[:until].to_i) : Time.current
  end

  def validate_report_range
    return if report_since <= report_until && report_until - report_since <= MAX_REPORT_RANGE

    render_could_not_create_error(I18n.t('conversation_returns.errors.invalid_range'))
  end
end
