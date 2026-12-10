# == Schema Information
#
# Table name: evolution_go_settings
#
#  id         :bigint           not null, primary key
#  api_key    :text             not null
#  base_url   :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#

# The Evolution Go server of the installation (unofficial WhatsApp), set by a super admin
# in the dashboard. Without one, EVOLUTION_GO_URL and EVOLUTION_GO_API_KEY apply, which the
# KzNet stack fills for its own evolution-go service.
class EvolutionGoSetting < ApplicationRecord
  encrypts :api_key

  validates :base_url, presence: true, length: { maximum: 255 }, format: { with: %r{\Ahttps?://}i }
  validates :api_key, presence: true
  validate :single_setting, on: :create

  def self.base_url
    first&.base_url.presence || ENV.fetch('EVOLUTION_GO_URL', nil)
  end

  def self.api_key
    first&.api_key.presence || ENV.fetch('EVOLUTION_GO_API_KEY', nil)
  end

  private

  def single_setting
    errors.add(:base, 'Evolution Go is already set up') if EvolutionGoSetting.exists?
  end
end
