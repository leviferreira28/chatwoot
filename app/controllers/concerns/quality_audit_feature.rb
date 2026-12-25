# Relatórios › Auditoria answers only in accounts whose plan includes it
# (Super Admin › Contas › Plano)
module QualityAuditFeature
  extend ActiveSupport::Concern

  included do
    before_action :ensure_quality_audit_enabled
  end

  private

  def ensure_quality_audit_enabled
    head :not_found unless Current.account.feature_enabled?('quality_audit')
  end
end
