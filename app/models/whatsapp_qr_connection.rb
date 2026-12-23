# == Schema Information
#
# Table name: whatsapp_qr_connections
#
#  id             :bigint           not null, primary key
#  connected_at   :datetime
#  instance_token :text             not null
#  phone_number   :string
#  provider       :string           default("evolution_go"), not null
#  status         :string           default("disconnected"), not null
#  webhook_token  :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint           not null
#  inbox_id       :bigint           not null
#  instance_id    :string
#
# Indexes
#
#  index_whatsapp_qr_connections_on_account_id     (account_id)
#  index_whatsapp_qr_connections_on_inbox_id       (inbox_id) UNIQUE
#  index_whatsapp_qr_connections_on_webhook_token  (webhook_token) UNIQUE
#

# Unofficial WhatsApp (QR code) behind an API inbox: one instance per inbox on the chosen
# engine (see WhatsappQrServer::PROVIDERS). The engine posts its events to
# /webhooks/whatsapp_qr?token=webhook_token.
class WhatsappQrConnection < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'whatsapp_session', label: ->(record) { record.inbox&.name },
             fields: { only: %w[inbox_id provider phone_number] }

  STATUSES = %w[disconnected connecting connected paused].freeze
  # WhatsApp closes linked devices now and then (503, end of stream) and the engine is back in
  # seconds: a drop is announced only if it lasts this long
  LOSS_GRACE = 60.seconds

  belongs_to :account
  belongs_to :inbox

  encrypts :instance_token
  has_secure_token :webhook_token

  validates :inbox_id, uniqueness: true
  validates :status, inclusion: { in: STATUSES }
  validates :provider, inclusion: { in: WhatsappQrServer::PROVIDERS }
  validate :inbox_is_api_channel

  before_validation :generate_instance_token, on: :create
  # A connected session that drops by itself is "lost" until connected again; the inbox's
  # people are warned both ways once the drop passes LOSS_GRACE (an administrator's logout is
  # not a loss)
  before_update :track_loss, if: :will_save_change_to_status?
  before_destroy :delete_instance
  # The inbox list the agents keep shows whether the session is connected
  after_update_commit :refresh_inbox_list, if: :saved_change_to_status?
  after_update_commit :announce_loss, if: :saved_change_to_lost_at?

  attr_accessor :manual_logout

  scope :lost, -> { where.not(lost_at: nil) }
  # Lost for longer than the grace: what the banner shows
  scope :lost_for_good, -> { where(lost_at: ..LOSS_GRACE.ago) }

  def instance_name
    "kzchat-#{account_id}-#{inbox_id}"
  end

  def client
    WhatsappQr::Client.for(self)
  end

  def webhook_url
    base = ENV.fetch('WHATSAPP_QR_WEBHOOK_BASE_URL', ENV.fetch('FRONTEND_URL', ''))
    "#{base.delete_suffix('/')}/webhooks/whatsapp_qr?token=#{webhook_token}"
  end

  # While an official WhatsApp inbox uses this one to send its messages (hybrid mode),
  # the official inbox owns the conversations and this one only carries messages out
  def hybrid_transport?
    Channel::Whatsapp.exists?(hybrid_transport_inbox_id: inbox_id)
  end

  # The same number is on an official inbox in use (not inactivated nor archived): that inbox
  # receives every message, so this session must not open conversations of its own
  def official_line_active?
    line = inbox.whatsapp_line
    return false if line.blank?

    officials = inbox.account.inboxes.where(channel_type: 'Channel::Whatsapp', inactive_at: nil, archived_at: nil).includes(:channel)
    officials.any? { |official| official.whatsapp_line == line }
  end

  private

  def refresh_inbox_list
    account.update_cache_key('inbox')
  end

  def track_loss
    if status == 'connected'
      @drop_lasted = lost_at && (Time.current - lost_at)
      self.lost_at = nil
    elsif status_was == 'connected' && status == 'disconnected' && !manual_logout
      self.lost_at = Time.current
    end
  end

  # The "lost" alert waits for the grace and goes only if this same drop goes on; "back" only
  # follows a drop that was announced
  def announce_loss
    if lost_at.present?
      WhatsappQr::StatusAlertJob.set(wait: LOSS_GRACE).perform_later(id, 'lost', lost_at.to_i)
    elsif @drop_lasted && @drop_lasted >= LOSS_GRACE
      WhatsappQr::StatusAlertJob.perform_later(id, 'back')
    end
  end

  def generate_instance_token
    self.instance_token ||= SecureRandom.hex(24)
  end

  def inbox_is_api_channel
    errors.add(:inbox, 'must be an API inbox') unless inbox&.channel_type == 'Channel::Api'
  end

  # The inbox is gone, so is its WhatsApp session; a stale instance is left behind only
  # when the engine is unreachable, and an admin can remove it there
  def delete_instance
    return if instance_id.blank?

    client.delete_instance
  rescue WhatsappQr::Error => e
    Rails.logger.warn "[WhatsApp QR] could not delete instance #{instance_name}: #{e.message}"
  end
end
