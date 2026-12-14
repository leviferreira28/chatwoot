# How a team distributes its queue (AssignmentRules, stored in distribution_config): the
# format, the time to start, the conversations in a row and the simultaneous limit. The limit
# counts each agent's open conversations in every team together; for an agent in several
# teams the smallest limit wins, as does their own limit in a team when it is smaller.
module TeamDistributionSettings
  extend ActiveSupport::Concern
  include AssignmentRules

  included do
    validate :validate_team_distribution_settings
  end

  def distribution_weights
    team_members.pluck(:user_id, :distribution_weight).to_h
  end

  private

  def assignment_rules
    distribution_config || {}
  end

  def validate_team_distribution_settings
    validate_assignment_rules(:distribution_config)
  end
end
