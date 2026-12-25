# == Schema Information
#
# Table name: permission_groups
#
#  id          :bigint           not null, primary key
#  name        :string           not null
#  permissions :jsonb            not null
#  report_keys :jsonb            not null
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

  KEYS = %w[view_audit return_to_queue mark_loyalty monitor_team view_reports].freeze
  # The reports a group with "Ver relatórios" sees
  REPORT_KEYS = %w[overview conversations agents inboxes teams labels csat sla bot pauses returns calls meta audit].freeze

  belongs_to :account
  has_many :account_users, dependent: :nullify

  validates :name, presence: true, uniqueness: { scope: :account_id }, length: { maximum: 60 }
  validate :known_permissions
  validate :known_reports

  def allows?(key)
    permissions.include?(key)
  end

  def allows_report?(key)
    allows?('view_reports') && report_keys.include?(key)
  end

  private

  def known_permissions
    errors.add(:permissions, 'has an unknown permission') unless permissions.is_a?(Array) && (permissions - KEYS).empty?
  end

  def known_reports
    errors.add(:report_keys, 'has an unknown report') unless report_keys.is_a?(Array) && (report_keys - REPORT_KEYS).empty?
  end
end
