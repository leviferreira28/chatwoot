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

    # The account's plan limits how many channels of each kind it has (AccountKzPlan)
    before_create :ensure_plan_allows_channel

    # Inactivated by an administrator (Inboxes::ActivationService): no sending, history stays
    scope :inactive, -> { where.not(inactive_at: nil) }
    # Archived: out of use and out of the lists, the history kept (Inboxes::ArchiveService)
    scope :archived, -> { where.not(archived_at: nil) }
    scope :not_archived, -> { where(archived_at: nil) }
    # Official WhatsApp inboxes that send through this one in hybrid mode; they fall back to
    # sending on their own when it is deleted
    has_many :hybrid_whatsapp_channels, class_name: 'Channel::Whatsapp', foreign_key: :hybrid_transport_inbox_id,
                                        inverse_of: :hybrid_transport_inbox, dependent: :nullify
  end

  def inactive?
    inactive_at.present?
  end

  # The WhatsApp number behind the inbox (official or QR Code) in one form for comparing:
  # digits only and, for Brazilian mobiles, without the ninth digit one side may omit
  def whatsapp_line
    raw = channel.try(:phone_number) if channel_type == 'Channel::Whatsapp'
    raw ||= whatsapp_qr_connection&.phone_number
    digits = raw.to_s.gsub(/\D/, '')
    return if digits.blank?

    digits.match?(/\A55\d{2}9\d{8}\z/) ? digits.sub(/\A(55\d{2})9/, '\\1') : digits
  end

  # Inboxes that can receive this one's conversations ("Transferir atendimentos"): the same
  # WhatsApp number, active, and not just carrying an official inbox in hybrid mode
  def migration_targets
    line = whatsapp_line
    return [] if line.blank?

    account.inboxes.where(inactive_at: nil).where.not(id: id)
           .includes(:channel, :whatsapp_qr_connection, :hybrid_whatsapp_channels)
           .select { |inbox| inbox.hybrid_whatsapp_channels.empty? && inbox.whatsapp_line == line }
  end

  private

  def ensure_plan_allows_channel
    raise CustomExceptions::Inbox::PlanLimitExceeded.new({}) if account.inbox_limit_reached?(channel_type)
  end
end
