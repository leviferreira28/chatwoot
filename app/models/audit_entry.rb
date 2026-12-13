# == Schema Information
#
# Table name: audit_entries
#
#  id           :bigint           not null, primary key
#  action       :string           not null
#  details      :jsonb            not null
#  record_label :string
#  record_type  :string           not null
#  remote_ip    :string
#  screen       :string           not null
#  user_name    :string
#  created_at   :datetime         not null
#  account_id   :bigint           not null
#  record_id    :bigint
#  user_id      :bigint
#
# Indexes
#
#  index_audit_entries_on_account_id_and_created_at                (account_id,created_at)
#  index_audit_entries_on_record_type_and_record_id_and_created_at  (record_type,record_id,created_at)
#

# "Auditoria" › Alterações: who created, changed or deleted a record of a settings screen (or did a
# sensitive action in a conversation), from which IP, with each field before and after in
# details ({ field => [before, after] }). The user and IP come from the request (Current);
# changes made by the system (jobs, the bot) have no user. Entries are never edited and are
# deleted after RETENTION.
class AuditEntry < ApplicationRecord
  RETENTION = 365.days

  # Not validated: records of an account being deleted are still audited while it goes
  belongs_to :account, optional: true
  belongs_to :user, optional: true

  validates :action, :screen, :record_type, presence: true

  # target: { record:, label:, account_id: }
  def self.record!(action:, screen:, target:, details: {})
    user = Current.user.is_a?(User) ? Current.user : nil
    record = target.fetch(:record)
    create!(
      account_id: target.fetch(:account_id), user: user, user_name: user&.available_name, remote_ip: Current.remote_ip,
      action: action, screen: screen, record_type: record.class.name, record_id: record.id,
      record_label: target.fetch(:label).to_s.truncate(120), details: details
    )
  end

  # Filters of the "Alterações" screen
  FILTER_COLUMNS = { user_id: :user_id, audit_action: :action, screen: :screen }.freeze

  def self.matching(filters)
    conditions = FILTER_COLUMNS.filter_map { |param, column| [column, filters[param]] if filters[param].present? }.to_h
    conditions[:remote_ip] = filters[:ip].strip if filters[:ip].present?
    if filters[:record_id].present?
      conditions[:record_type] = filters[:record_type]
      conditions[:record_id] = filters[:record_id]
    end
    where(conditions)
  end
end
