# == Schema Information
#
# Table name: account_voip_settings
#
#  id                :bigint           not null, primary key
#  dial_strip_prefix :string           default(""), not null
#  provider_name     :string
#  sip_domain        :string           not null
#  webhook_token     :string           not null
#  websocket_url     :string           not null
#  whatsapp_route_enabled :boolean       default(FALSE), not null
#  whatsapp_route_prefix  :string        default(""), not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  account_id        :bigint           not null
#
# Indexes
#
#  index_account_voip_settings_on_account_id     (account_id) UNIQUE
#  index_account_voip_settings_on_webhook_token  (webhook_token) UNIQUE
#

# The PBX an account's softphones register to (any SIP server with WebRTC over WSS,
# e.g. Asterisk, Issabel or VMix) and the secret token of its call-events webhook. A PBX
# with a route to the customers' WhatsApp takes the route identifier dialed before the
# number; agents then choose between the phone line and WhatsApp when calling.
class AccountVoipSetting < ApplicationRecord
  HOSTNAME = /\A[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+\z/i

  belongs_to :account
  has_secure_token :webhook_token, length: 48

  validates :account_id, uniqueness: true
  validates :provider_name, length: { maximum: 60 }
  validates :sip_domain, format: { with: HOSTNAME }
  validates :dial_strip_prefix, format: { with: /\A\d{0,4}\z/ }
  validates :whatsapp_route_prefix, format: { with: /\A\d{0,10}\z/ }
  validates :whatsapp_route_prefix, presence: true, if: :whatsapp_route_enabled?
  validate :websocket_url_uses_wss

  private

  def websocket_url_uses_wss
    uri = URI.parse(websocket_url.to_s)
    return if uri.is_a?(URI::Generic) && uri.scheme == 'wss' && uri.host.present?

    errors.add(:websocket_url, I18n.t('voip_settings.errors.websocket_url'))
  rescue URI::InvalidURIError
    errors.add(:websocket_url, I18n.t('voip_settings.errors.websocket_url'))
  end
end
