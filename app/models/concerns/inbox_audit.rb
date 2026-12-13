# Changes to an inbox's settings (distribution, greeting, hours, CSAT...) go to the audit
module InboxAudit
  extend ActiveSupport::Concern

  included do
    include KzAuditable
    kz_audited screen: 'inbox', label: :name, except: %w[channel_id channel_type]
  end
end
