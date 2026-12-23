# The agents of a channel are the members of the teams that serve it ("Canais do time"):
# a team that starts serving the channel brings its members, one that stops takes away those
# no other team of the channel keeps, and the same when someone joins or leaves a team.
# Administrators see every channel anyway.
class Inboxes::TeamAccessSync
  pattr_initialize [:inbox!]

  def grant(user_ids)
    inbox.add_members(user_ids - member_ids)
  end

  def revoke(user_ids)
    inbox.remove_members(user_ids - team_member_ids)
  end

  # The whole channel at once, when it starts being run by teams: whoever is in none of its
  # teams leaves it
  def perform
    grant(team_member_ids)
    inbox.remove_members(member_ids - team_member_ids)
  end

  private

  def member_ids
    inbox.inbox_members.pluck(:user_id)
  end

  def team_member_ids
    @team_member_ids ||= TeamMember.where(team_id: inbox.team_inboxes.select(:team_id)).distinct.pluck(:user_id)
  end
end
