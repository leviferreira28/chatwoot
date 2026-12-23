# "Canais do time" seen from the channel: the teams that serve it, chosen when the channel
# is created and in its Agentes tab. Their members are the channel's agents.
module InboxTeams
  extend ActiveSupport::Concern

  included do
    has_many :team_inboxes, dependent: :delete_all
    has_many :teams, through: :team_inboxes
    # The default team takes the channel's conversations with no team, so it serves the channel
    after_save :make_default_team_serve_it, if: :saved_change_to_auto_assignment_config?
  end

  # Replaces the teams with these; each link created or removed syncs the channel's agents
  def assign_teams(team_ids)
    wanted_ids = account.teams.where(id: team_ids).pluck(:id)
    transaction do
      team_inboxes.where.not(team_id: wanted_ids).destroy_all
      (wanted_ids - team_inboxes.pluck(:team_id)).each { |team_id| team_inboxes.create!(team_id: team_id) }
    end
  end

  private

  def make_default_team_serve_it
    default_team&.serve_inbox!(self)
  end
end
