# == Schema Information
#
# Table name: whatsapp_qr_servers
#
#  id         :bigint           not null, primary key
#  api_key    :text             not null
#  base_url   :string           not null
#  provider   :string           default("evolution_go"), not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_whatsapp_qr_servers_on_provider  (provider) UNIQUE
#

# Server of each unofficial WhatsApp engine, set by a super admin in the dashboard.
# Without one, the engine's variables apply, which the KzNet stack fills for its own
# evolution-go, evolution-api and zapo-gateway services.
class WhatsappQrServer < ApplicationRecord
  PROVIDERS = %w[evolution_go evolution_api zapo].freeze
  ENVIRONMENT = {
    'evolution_go' => %w[EVOLUTION_GO_URL EVOLUTION_GO_API_KEY],
    'evolution_api' => %w[EVOLUTION_API_URL EVOLUTION_API_KEY],
    'zapo' => %w[ZAPO_URL ZAPO_API_KEY]
  }.freeze

  encrypts :api_key

  validates :provider, inclusion: { in: PROVIDERS }, uniqueness: true
  validates :base_url, presence: true, length: { maximum: 255 }, format: { with: %r{\Ahttps?://}i }
  validates :api_key, presence: true

  def self.base_url(provider)
    find_by(provider: provider)&.base_url.presence || ENV.fetch(ENVIRONMENT.fetch(provider).first, nil)
  end

  def self.api_key(provider)
    find_by(provider: provider)&.api_key.presence || ENV.fetch(ENVIRONMENT.fetch(provider).last, nil)
  end

  def self.environment_url(provider)
    url_variable, key_variable = ENVIRONMENT.fetch(provider)
    ENV.fetch(url_variable, nil) if ENV[key_variable].present?
  end
end
