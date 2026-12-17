# == Schema Information
#
# Table name: kz_plans
#
#  id           :bigint           not null, primary key
#  agents_limit :integer
#  description  :string
#  features     :jsonb            not null
#  highlighted  :boolean          default(FALSE), not null
#  inbox_limits :jsonb            not null
#  name         :string           not null
#  position     :integer          default(0), not null
#  price_cents  :integer          default(0), not null
#  visible      :boolean          default(FALSE), not null
#  trial_days   :integer          default(0), not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#

# A plan the tenants (accounts) are on (Super Admin › Planos): price, trial, how many agents
# and channels of each kind it allows (blank = no limit) and the features it includes, which
# is the most the account gets. Public plans show on the pricing page and in the sign-up.
class KzPlan < ApplicationRecord
  # Channel kinds a plan can limit, by the inbox channel types they count
  INBOX_KINDS = {
    'whatsapp_official' => %w[Channel::Whatsapp],
    'whatsapp_qr' => %w[Channel::Api],
    'instagram_facebook' => %w[Channel::Instagram Channel::FacebookPage],
    'email' => %w[Channel::Email],
    'web_widget' => %w[Channel::WebWidget]
  }.freeze
  INBOX_LIMIT_KEYS = (%w[total] + INBOX_KINDS.keys).freeze
  MAX_TRIAL_DAYS = 90

  has_many :accounts, dependent: :restrict_with_error

  scope :ordered, -> { order(:position, :id) }
  scope :listed, -> { where(visible: true).ordered }

  validates :name, presence: true, length: { maximum: 60 }
  validates :description, length: { maximum: 300 }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :trial_days, numericality: { only_integer: true, in: 0..MAX_TRIAL_DAYS }
  validates :agents_limit, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :position, numericality: { only_integer: true }
  validate :acceptable_inbox_limits
  validate :known_features

  # Features a plan can include: the account features the Super Admin can switch, without
  # Chatwoot's internal, deprecated, hidden and premium ones
  def self.selectable_features
    SuperAdmin::AccountFeaturesHelper.account_features.reject do |feature|
      feature['chatwoot_internal'] || feature['deprecated'] || feature['hidden'] || feature['premium']
    end
  end

  def self.inbox_kind(channel_type)
    INBOX_KINDS.find { |_kind, types| types.include?(channel_type) }&.first
  end

  def inbox_limit(kind)
    inbox_limits[kind]
  end

  def price
    price_cents / 100.0
  end

  private

  def acceptable_inbox_limits
    return errors.add(:inbox_limits, :invalid) unless inbox_limits.is_a?(Hash)

    valid = inbox_limits.all? { |key, value| INBOX_LIMIT_KEYS.include?(key) && value.is_a?(Integer) && value >= 0 }
    errors.add(:inbox_limits, :invalid) unless valid
  end

  def known_features
    names = self.class.selectable_features.pluck('name')
    errors.add(:features, :invalid) unless features.is_a?(Array) && (features - names).empty?
  end
end
