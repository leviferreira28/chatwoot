# A conversation handed to a team (by an agent, the AI, an automation or the API) makes its
# channel one of the team's ("Canais do time"), so the team's members can open it. The
# dashboard offers only the channel's teams; this covers everything else.
module ConversationTeamChannel
  extend ActiveSupport::Concern

  included do
    after_save :make_channel_one_of_the_teams, if: :saved_change_to_team_id?
  end

  private

  def make_channel_one_of_the_teams
    team&.serve_inbox!(inbox)
  end
end
