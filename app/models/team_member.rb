# == Schema Information
#
# Table name: team_members
#
#  id         :bigint           not null, primary key
#  created_at :datetime         not null
#  assignment_limit         :integer
#  distribution_weight      :integer          default(1), not null
#  receives_auto_assignment :boolean          default(TRUE), not null
#  supervisor               :boolean          default(FALSE), not null
#  updated_at :datetime         not null
#  team_id    :bigint           not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_team_members_on_team_id              (team_id)
#  index_team_members_on_team_id_and_user_id  (team_id,user_id) UNIQUE
#  index_team_members_on_user_id              (user_id)
#
class TeamMember < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'team_member', label: ->(record) { "#{record.user&.available_name} › #{record.team&.name}" },
             account: ->(record) { record.team&.account_id }

  belongs_to :user
  belongs_to :team
  validates :user_id, uniqueness: { scope: :team_id }
  # Weight in the "por peso" distribution: a weight of 2 gets twice the conversations of 1
  validates :distribution_weight, numericality: { only_integer: true, in: 1..10 }
  # The agent's own simultaneous limit in this team; blank uses the inbox's limit
  validates :assignment_limit, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  scope :receiving_auto_assignment, -> { where(receives_auto_assignment: true) }
  # Supervisors follow their team on the live monitor

  after_commit :invalidate_filtered_unread_count_visibility, on: [:create, :destroy]
  # Joining or leaving a team gives or takes the team's channels ("Canais do time")
  after_create_commit :grant_team_channels
  after_destroy_commit :revoke_team_channels

  private

  def grant_team_channels
    team_channels.each { |inbox| Inboxes::TeamAccessSync.new(inbox: inbox).grant([user_id]) }
  end

  def revoke_team_channels
    team_channels.each { |inbox| Inboxes::TeamAccessSync.new(inbox: inbox).revoke([user_id]) }
  end

  def team_channels
    Inbox.where(id: TeamInbox.where(team_id: team_id).select(:inbox_id))
  end

  def invalidate_filtered_unread_count_visibility
    ::Conversations::UnreadCounts::FilteredCountInvalidator.new(team&.account).user_visibility_changed!(user_id: user_id)
  end
end

TeamMember.include_mod_with('Audit::TeamMember')
