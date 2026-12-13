# "Devoluções" report: conversations that went back to the queue from an agent
class Api::V1::Accounts::ConversationReturnsController < Api::V1::Accounts::BaseController
  MAX_REPORT_RANGE = 92.days
  DEFAULT_REPORT_RANGE = 7.days
  MAX_REPORT_ROWS = 5000

  before_action :check_authorization
  before_action :validate_report_range

  def index
    @conversation_returns = ConversationReturn.where(account: Current.account, created_at: report_since..report_until)
    @conversation_returns = @conversation_returns.where(user_id: params[:user_id]) if params[:user_id].present?
    @conversation_returns = @conversation_returns.where(kind: params[:kind]) if ConversationReturn::KINDS.include?(params[:kind])
    @conversation_returns = @conversation_returns.includes(:user, :returned_by, :conversation, :team)
                                                 .order(created_at: :desc).limit(MAX_REPORT_ROWS)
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
