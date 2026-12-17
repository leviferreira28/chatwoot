# KzNet support access (Super Admin › Contas › Acessar como suporte): a Super Admin enters a
# tenant as an administrator that takes no conversations or calls, until support_expires_at,
# when the membership is removed (SupportAccess::ExpireJob, and on the next request)
module AccountUserSupport
  extend ActiveSupport::Concern

  SUPPORT_DURATION = 1.hour

  included do
    scope :support, -> { where.not(support_expires_at: nil) }
    scope :without_support, -> { where(support_expires_at: nil) }
    scope :support_expired, -> { where(support_expires_at: ...Time.current) }
  end

  def support?
    support_expires_at.present?
  end

  def support_expired?
    support? && support_expires_at.past?
  end
end
