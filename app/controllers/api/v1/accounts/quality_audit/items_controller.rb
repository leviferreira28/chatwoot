# Relatórios › Auditoria: one audited conversation, with each criterion, its justification and
# the AI's points and recommendation
class Api::V1::Accounts::QualityAudit::ItemsController < Api::V1::Accounts::BaseController
  include QualityAuditFeature

  before_action -> { check_authorization(:quality_audit) }

  def show
    item = QualityAuditItem.where(account_id: Current.account.id).includes(:user, :team, :conversation).find(params[:id])
    render json: { id: item.id, status: item.status, score: item.score&.to_f, classification: item.classification,
                   critical: item.critical, audio_limited: item.audio_limited, error: item.error,
                   conversation_id: item.conversation&.display_id, user: { id: item.user_id, name: item.user&.name },
                   team: { id: item.team_id, name: item.team&.name }, result: item.result }
  end
end
