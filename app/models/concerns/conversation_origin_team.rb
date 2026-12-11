# The first team a conversation went to (usually chosen by the bot's triage). Returning a
# conversation to the queue sends it back there, even after transfers to other teams.
module ConversationOriginTeam
  extend ActiveSupport::Concern

  ORIGIN_TEAM_KEY = 'origin_team_id'.freeze

  included do
    before_save :remember_origin_team, if: -> { team_id.present? && origin_team_id.nil? }
  end

  def origin_team_id
    additional_attributes.to_h[ORIGIN_TEAM_KEY]
  end

  def origin_team
    account.teams.find_by(id: origin_team_id) || team
  end

  private

  def remember_origin_team
    self.additional_attributes = additional_attributes.to_h.merge(ORIGIN_TEAM_KEY => team_id)
  end
end
