# == Schema Information
#
# Table name: teams
#
#  id                      :bigint           not null, primary key
#  allow_auto_assign       :boolean          default(TRUE)
#  business_hours          :jsonb            not null
#  business_hours_enabled  :boolean          default(FALSE), not null
#  business_hours_timezone :string           default("America/Bahia"), not null
#  description             :text
#  icon                    :string           default("")
#  icon_color              :string           default("")
#  name                    :string           not null
#  out_of_office_message   :text
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#
# Indexes
#
#  index_teams_on_account_id           (account_id)
#  index_teams_on_name_and_account_id  (name,account_id) UNIQUE
#
class Team < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'team', label: :name

  include AccountCacheRevalidator
  include TeamBusinessHours

  belongs_to :account
  has_many :team_members, dependent: :destroy_async
  has_many :members, through: :team_members, source: :user
  has_many :conversations, dependent: :nullify

  before_destroy :capture_filtered_unread_count_member_ids, prepend: true
  after_destroy_commit :invalidate_filtered_unread_counts_after_destroy

  validates :name,
            presence: { message: I18n.t('errors.validations.presence') },
            uniqueness: { scope: :account_id }

  before_validation do
    self.name = name.gsub(/[[:cntrl:]]/, '').strip.downcase if attribute_present?('name')
  end

  # Adds multiple members to the team
  # @param user_ids [Array<Integer>] Array of user IDs to add as members
  # @return [Array<User>] Array of newly added members
  def add_members(user_ids)
    team_members_to_create = user_ids.map { |user_id| { user_id: user_id } }
    created_members = team_members.create(team_members_to_create)
    added_users = created_members.filter_map(&:user)

    update_account_cache if created_members.any?(&:persisted?)
    added_users
  end

  # Members the automatic distribution can hand conversations to (the team page lets an
  # admin take an agent out of the distribution; they still get transfers)
  def auto_assignable_member_ids
    team_members.receiving_auto_assignment.pluck(:user_id)
  end

  def distribution_weights
    team_members.pluck(:user_id, :distribution_weight).to_h
  end

  # Agents with their own simultaneous limit in this team (user id => limit)
  def assignment_limits
    team_members.where.not(assignment_limit: nil).pluck(:user_id, :assignment_limit).to_h
  end

  # Of those, the ones already holding that many open conversations of the team (on hold don't count)
  def agent_ids_at_own_limit
    limits = assignment_limits
    return [] if limits.empty?

    counts = conversations.open.not_on_hold.where(assignee_id: limits.keys).group(:assignee_id).count
    limits.select { |user_id, limit| counts.fetch(user_id, 0) >= limit }.keys
  end

  # Of the given agents, those below their simultaneous limit: their own one in this team, or
  # the inbox's when they have none
  def user_ids_below_limit(user_ids, inbox)
    own_limits = assignment_limits
    at_own_limit = own_limits.empty? ? [] : agent_ids_at_own_limit
    at_inbox_limit = inbox.agent_ids_over_assignment_limit
    user_ids.reject { |user_id| own_limits.key?(user_id) ? at_own_limit.include?(user_id) : at_inbox_limit.include?(user_id) }
  end

  # Removes multiple members from the team
  # @param user_ids [Array<Integer>] Array of user IDs to remove
  # @return [void]
  def remove_members(user_ids)
    removed_members = team_members.where(user_id: user_ids).destroy_all
    update_account_cache if removed_members.any?
  end

  def messages
    account.messages.where(conversation_id: conversations.pluck(:id))
  end

  def reporting_events
    account.reporting_events.where(conversation_id: conversations.pluck(:id))
  end

  def push_event_data
    {
      id: id,
      name: name,
      icon: icon,
      icon_color: icon_color
    }
  end

  private

  def capture_filtered_unread_count_member_ids
    @filtered_unread_count_member_ids = team_members.pluck(:user_id)
  end

  def invalidate_filtered_unread_counts_after_destroy
    invalidator = ::Conversations::UnreadCounts::FilteredCountInvalidator.new(account)
    invalidator.conversation_changed!
    invalidator.users_visibility_changed!(user_ids: @filtered_unread_count_member_ids)
  end
end

Team.include_mod_with('Audit::Team')
