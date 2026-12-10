# == Schema Information
#
# Table name: evolution_go_connections
#
#  id             :bigint           not null, primary key
#  connected_at   :datetime
#  instance_token :text             not null
#  phone_number   :string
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
#  index_evolution_go_connections_on_account_id     (account_id)
#  index_evolution_go_connections_on_inbox_id       (inbox_id) UNIQUE
#  index_evolution_go_connections_on_webhook_token  (webhook_token) UNIQUE
#

# Unofficial WhatsApp (QR code) behind an API inbox: one Evolution Go instance per
# inbox. Evolution Go posts its events to /webhooks/evolution_go?token=webhook_token.
class EvolutionGoConnection < ApplicationRecord
  STATUSES = %w[disconnected connecting connected].freeze
  # Events the inbox needs from Evolution Go: messages (1:1 chats) and the session state
  WEBHOOK_EVENTS = %w[MESSAGE CONNECTION].freeze

  belongs_to :account
  belongs_to :inbox

  encrypts :instance_token
  has_secure_token :webhook_token

  validates :inbox_id, uniqueness: true
  validates :status, inclusion: { in: STATUSES }
  validate :inbox_is_api_channel

  before_validation :generate_instance_token, on: :create
  before_destroy :delete_instance

  def instance_name
    "kzchat-#{account_id}-#{inbox_id}"
  end

  def client
    EvolutionGo::Client.new(token: instance_token)
  end

  def webhook_url
    base = ENV.fetch('EVOLUTION_GO_WEBHOOK_BASE_URL', ENV.fetch('FRONTEND_URL', ''))
    "#{base.delete_suffix('/')}/webhooks/evolution_go?token=#{webhook_token}"
  end

  # While an official WhatsApp inbox uses this one to send its messages (hybrid mode),
  # the official inbox owns the conversations and this one only carries messages out
  def hybrid_transport?
    Channel::Whatsapp.exists?(hybrid_transport_inbox_id: inbox_id)
  end

  private

  def generate_instance_token
    self.instance_token ||= SecureRandom.hex(24)
  end

  def inbox_is_api_channel
    errors.add(:inbox, 'must be an API inbox') unless inbox&.channel_type == 'Channel::Api'
  end

  # The inbox is gone, so is its WhatsApp session; a stale instance is left behind only
  # when Evolution Go is unreachable, and an admin can remove it there
  def delete_instance
    return if instance_id.blank?

    EvolutionGo::Client.new.delete_instance(instance_id)
  rescue EvolutionGo::Client::Error => e
    Rails.logger.warn "[EvolutionGo] could not delete instance #{instance_id}: #{e.message}"
  end
end
