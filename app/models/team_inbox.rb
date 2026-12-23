# == Schema Information
#
# Table name: team_inboxes
#
#  id         :bigint           not null, primary key
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  inbox_id   :bigint           not null
#  team_id    :bigint           not null
#
# Indexes
#
#  index_team_inboxes_on_inbox_id              (inbox_id)
#  index_team_inboxes_on_team_id_and_inbox_id  (team_id,inbox_id) UNIQUE
#

# "Canais do time": the channels a team serves. The members of a channel's teams are its
# agents (Inboxes::TeamAccessSync); nobody is added to a channel directly on screen.
class TeamInbox < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'team_inbox', label: ->(record) { "#{record.team&.name} › #{record.inbox&.name}" },
             account: ->(record) { record.team&.account_id }

  belongs_to :team
  belongs_to :inbox

  validates :inbox_id, uniqueness: { scope: :team_id }
  validate :inbox_of_the_teams_account

  after_destroy :stop_being_the_default_team
  after_create_commit :grant_team_members
  after_destroy_commit :revoke_team_members

  private

  def inbox_of_the_teams_account
    errors.add(:inbox, :invalid) if inbox && team && inbox.account_id != team.account_id
  end

  # A team taken off the channel stops being its default team ("Time padrão do canal")
  def stop_being_the_default_team
    config = inbox.auto_assignment_config || {}
    return unless config['default_team_id'].to_s == team_id.to_s

    inbox.update!(auto_assignment_config: config.merge('default_team_id' => nil))
  end

  def grant_team_members
    Inboxes::TeamAccessSync.new(inbox: inbox).grant(team_member_ids)
  end

  # Also when the whole team is deleted: its members are removed later (destroy_async)
  def revoke_team_members
    return unless Inbox.exists?(inbox_id)

    Inboxes::TeamAccessSync.new(inbox: inbox).revoke(team_member_ids)
  end

  def team_member_ids
    TeamMember.where(team_id: team_id).pluck(:user_id)
  end
end
