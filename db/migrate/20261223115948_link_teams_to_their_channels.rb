# "Canais do time" starts from how things are: a team serves each channel where one of its
# members already works, plus the channel's default team. The channel's agents then become
# the members of those teams; a channel no team serves keeps its agents as they are.
class LinkTeamsToTheirChannels < ActiveRecord::Migration[7.1]
  def up
    Inbox.find_each do |inbox|
      team_ids = team_ids_for(inbox)
      next if team_ids.empty?

      team_ids.each { |team_id| TeamInbox.find_or_create_by!(team_id: team_id, inbox_id: inbox.id) }
      Inboxes::TeamAccessSync.new(inbox: inbox).perform
    end
  end

  def down
    TeamInbox.delete_all
  end

  private

  def team_ids_for(inbox)
    member_ids = InboxMember.where(inbox_id: inbox.id).select(:user_id)
    team_ids = Team.where(account_id: inbox.account_id).joins(:team_members).where(team_members: { user_id: member_ids }).distinct.pluck(:id)
    default_team_id = inbox.auto_assignment_config.to_h['default_team_id'].presence&.to_i
    return team_ids unless default_team_id && Team.exists?(id: default_team_id, account_id: inbox.account_id)

    team_ids | [default_team_id]
  end
end
