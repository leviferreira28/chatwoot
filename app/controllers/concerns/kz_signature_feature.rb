# The Assinatura KzChat screens and endpoints answer only in accounts whose plan includes it
# (Super Admin › Contas › Plano)
module KzSignatureFeature
  extend ActiveSupport::Concern

  included do
    before_action :ensure_kz_signature_enabled
  end

  private

  def ensure_kz_signature_enabled
    head :not_found unless Current.account.feature_enabled?('kz_signature')
  end
end
