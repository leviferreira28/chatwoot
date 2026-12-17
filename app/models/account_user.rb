# == Schema Information
#
# Table name: account_users
#
#  id                       :bigint           not null, primary key
#  accepts_calls            :boolean          default(TRUE), not null
#  accepts_conversations    :boolean          default(TRUE), not null
#  active_at                :datetime
#  auto_offline             :boolean          default(TRUE), not null
#  availability             :integer          default("online"), not null
#  role                     :integer          default("agent")
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  account_id               :bigint
#  agent_capacity_policy_id :bigint
#  custom_role_id           :bigint
#  inviter_id               :bigint
#  user_id                  :bigint
#
# Indexes
#
#  index_account_users_on_account_id                (account_id)
#  index_account_users_on_agent_capacity_policy_id  (agent_capacity_policy_id)
#  index_account_users_on_custom_role_id            (custom_role_id)
#  index_account_users_on_user_id                   (user_id)
#  uniq_user_id_per_account_id                      (account_id,user_id) UNIQUE
#

class AccountUser < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'agent', label: ->(record) { record.user&.available_name },
             fields: { only: %w[user_id role accepts_conversations accepts_calls] }

  include AvailabilityStatusable
  include AccountUserSupport

  belongs_to :account
  belongs_to :user
  belongs_to :inviter, class_name: 'User', optional: true
  belongs_to :permission_group, optional: true

  enum :role, { agent: 0, administrator: 1 }
  enum :availability, { online: 0, offline: 1, busy: 2 }

  accepts_nested_attributes_for :account

  after_create_commit :notify_creation, :create_notification_setting
  after_destroy :notify_deletion, :remove_user_from_account
  after_destroy_commit :close_account_streams
  after_save :update_presence_in_redis, if: :saved_change_to_availability?
  after_commit :distribute_waiting_conversations, on: :update, if: -> { saved_change_to_availability? && online? }
  after_commit :invalidate_filtered_unread_count_visibility, on: [:create, :destroy]
  after_update_commit :invalidate_filtered_unread_count_visibility_update, if: :filtered_unread_count_visibility_changed?

  validates :user_id, uniqueness: { scope: :account_id }
  validate :accepts_conversations_or_calls
  validate :permission_group_in_account

  def create_notification_setting
    setting = user.notification_settings.new(account_id: account.id)
    setting.selected_email_flags = [:email_conversation_assignment]
    setting.selected_push_flags = [:push_conversation_assignment]
    setting.save!
  end

  def remove_user_from_account
    ::Agents::DestroyJob.perform_later(account, user)
  end

  def permissions
    administrator? ? ['administrator'] : ['agent']
  end

  # "Grupos de permissão": administrators may do everything; an agent in a group, what the
  # group allows; an agent in no group keeps the defaults: return conversations to the
  # queue, and keep customers only when the account lets agents do it
  def kz_allowed?(key)
    return true if administrator?
    return permission_group.allows?(key) if permission_group

    case key
    when 'return_to_queue' then true
    when 'mark_loyalty' then account.agents_mark_loyalty == true
    else false
    end
  end

  # A report: administrators see all; an agent, those their group's "Ver relatórios" lists
  def kz_report_allowed?(key)
    administrator? || permission_group&.allows_report?(key) || false
  end

  # What the dashboard's route guards read besides the role (kz_view_audit, kz_report_csat...)
  def kz_permission_keys
    keys = PermissionGroup::KEYS.select { |key| kz_allowed?(key) }.map { |key| "kz_#{key}" }
    keys + PermissionGroup::REPORT_KEYS.select { |key| kz_report_allowed?(key) }.map { |key| "kz_report_#{key}" }
  end

  def push_event_data
    {
      id: id,
      availability: availability,
      role: role,
      user_id: user_id
    }
  end

  private

  def notify_creation
    Rails.configuration.dispatcher.dispatch(AGENT_ADDED, Time.zone.now, account: account)
  end

  def notify_deletion
    Rails.configuration.dispatcher.dispatch(AGENT_REMOVED, Time.zone.now, account: account)
  end

  def close_account_streams
    ActionCable.server.broadcast(RoomChannel.account_user_stream(account_id, user_id), { event: 'account_user.removed' })
  end

  def update_presence_in_redis
    OnlineStatusTracker.set_status(account.id, user.id, availability)
  end

  # Back online (by hand or at the end of a pause): the waiting queue comes to them now
  def distribute_waiting_conversations
    AutoAssignment::AgentAvailableTrigger.new(account_id: account_id, user_id: user_id).perform
  end

  def filtered_unread_count_visibility_changed?
    previous_changes.key?('role') || previous_changes.key?('custom_role_id')
  end

  def invalidate_filtered_unread_count_visibility
    ::Conversations::UnreadCounts::FilteredCountInvalidator.new(account).user_visibility_changed!(user_id: user_id)
  end

  def invalidate_filtered_unread_count_visibility_update
    dispatch_account_cache_invalidated if invalidate_filtered_unread_count_visibility
  end

  def dispatch_account_cache_invalidated
    Rails.configuration.dispatcher.dispatch(ACCOUNT_CACHE_INVALIDATED, Time.zone.now, account: account, cache_keys: account.cache_keys)
  end

  def accepts_conversations_or_calls
    return if support? || accepts_conversations || accepts_calls

    errors.add(:base, I18n.t('errors.account_user.no_work_preference'))
  end

  # A group from another account would hand out permissions this account never set
  def permission_group_in_account
    return if permission_group.nil? || permission_group.account_id == account_id

    errors.add(:permission_group, :invalid)
  end
end

AccountUser.prepend_mod_with('AccountUser')
AccountUser.include_mod_with('Audit::AccountUser')
AccountUser.include_mod_with('Concerns::AccountUser')
