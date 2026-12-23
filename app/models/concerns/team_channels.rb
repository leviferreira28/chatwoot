# "Canais do time" seen from the team: the channels it serves, chosen in the team's form,
# and the rule that whoever hands a conversation to the team makes its channel one of them
module TeamChannels
  extend ActiveSupport::Concern

  included do
    has_many :team_inboxes, dependent: :destroy
    has_many :inboxes, through: :team_inboxes
  end

  # Replaces the channels with these; each link created or removed syncs the channel's agents
  def assign_inboxes(inbox_ids)
    wanted_ids = account.inboxes.where(id: inbox_ids).pluck(:id)
    transaction do
      team_inboxes.where.not(inbox_id: wanted_ids).destroy_all
      (wanted_ids - team_inboxes.pluck(:inbox_id)).each { |inbox_id| team_inboxes.create!(inbox_id: inbox_id) }
    end
  end

  def serve_inbox!(inbox)
    team_inboxes.find_or_create_by!(inbox: inbox)
  end
end
