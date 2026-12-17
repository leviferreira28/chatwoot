# KzNet additions to inboxes: the audit of their settings, the WhatsApp QR Code connection,
# hybrid sending and the PBX route for WhatsApp calls
module InboxKznet
  extend ActiveSupport::Concern

  included do
    include KzAuditable
    # Changes to an inbox's settings (distribution, greeting, hours, CSAT...) go to the audit
    kz_audited screen: 'inbox', label: :name, fields: { except: %w[channel_id channel_type] }

    # Identifier of the PBX route that calls this number's customers on WhatsApp
    validates :whatsapp_call_route, format: { with: /\A\d{1,10}\z/ }, allow_blank: true

    has_one :whatsapp_qr_connection, dependent: :destroy

    # Inactivated by an administrator (Inboxes::ActivationService): no sending, history stays
    scope :inactive, -> { where.not(inactive_at: nil) }
    # Official WhatsApp inboxes that send through this one in hybrid mode; they fall back to
    # sending on their own when it is deleted
    has_many :hybrid_whatsapp_channels, class_name: 'Channel::Whatsapp', foreign_key: :hybrid_transport_inbox_id,
                                        inverse_of: :hybrid_transport_inbox, dependent: :nullify
  end

  def inactive?
    inactive_at.present?
  end
end
