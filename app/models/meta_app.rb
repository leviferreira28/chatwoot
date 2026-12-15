# == Schema Information
#
# Table name: meta_apps
#
#  id               :bigint           not null, primary key
#  app_secret       :text             not null
#  configuration_id :string           not null
#  name             :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  app_id           :string           not null
#
# Indexes
#
#  index_meta_apps_on_app_id  (app_id) UNIQUE
#

# Another Meta app for the official WhatsApp's embedded signup, beside the installation's
# own (WHATSAPP_APP_*). The Super Admin registers it and picks the accounts that may use it:
# if one app is blocked by Meta, the channels made with the others keep working.
class MetaApp < ApplicationRecord
  encrypts :app_secret if Chatwoot.encryption_configured?

  has_many :meta_app_accounts, dependent: :destroy
  has_many :accounts, through: :meta_app_accounts

  validates :name, :app_id, :app_secret, :configuration_id, presence: true
  validates :app_id, uniqueness: true

  # The app a channel was created with, read from its provider_config
  def self.for_channel(channel)
    app_id = channel.try(:provider_config).to_h['meta_app_id']
    app_id.present? ? find_by(id: app_id) : nil
  end
end
