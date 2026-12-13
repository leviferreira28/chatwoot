# == Schema Information
#
# Table name: pause_reasons
#
#  id                   :bigint           not null, primary key
#  active               :boolean          default(TRUE), not null
#  max_duration_minutes :integer
#  name                 :string           not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#
# Indexes
#
#  index_pause_reasons_on_account_id  (account_id)
#
class PauseReason < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'pause_reason', label: :name

  belongs_to :account
  has_many :agent_pauses, dependent: :restrict_with_error

  # Case-insensitive per account: a plain unique index can't back it, and a few pause reasons per
  # account written by admins don't justify an expression index
  validates :name, presence: true, length: { maximum: 60 }
  validates :name, uniqueness: { scope: :account_id, case_sensitive: false } # rubocop:disable Rails/UniqueValidationWithoutIndex
  validates :max_duration_minutes, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  scope :active, -> { where(active: true) }
end
