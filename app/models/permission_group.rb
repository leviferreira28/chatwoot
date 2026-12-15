# == Schema Information
#
# Table name: permission_groups
#
#  id          :bigint           not null, primary key
#  name        :string           not null
#  permissions :jsonb            not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#
# Indexes
#
#  index_permission_groups_on_account_id_and_name  (account_id,name) UNIQUE
#

# "Grupos de permissão": agents in a group may do what its permissions list. Administrators
# may do everything; an agent in no group keeps the defaults (AccountUser#kz_allowed?).
class PermissionGroup < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'permission_group', label: :name

  KEYS = %w[view_audit return_to_queue mark_loyalty monitor_team].freeze

  belongs_to :account
  has_many :account_users, dependent: :nullify

  validates :name, presence: true, uniqueness: { scope: :account_id }, length: { maximum: 60 }
  validate :known_permissions

  def allows?(key)
    permissions.include?(key)
  end

  private

  def known_permissions
    errors.add(:permissions, 'has an unknown permission') unless permissions.is_a?(Array) && (permissions - KEYS).empty?
  end
end
