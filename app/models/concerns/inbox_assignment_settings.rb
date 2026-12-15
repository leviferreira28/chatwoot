# Distribution settings of an inbox, stored in auto_assignment_config. The rules themselves
# (AssignmentRules) now live on each team; the inbox keeps them only for conversations with
# no team, and names the team that receives those (default_team_id, "time padrão do canal").
module InboxAssignmentSettings
  extend ActiveSupport::Concern
  include AssignmentRules

  DISTRIBUTION_MODES = AssignmentRules::DISTRIBUTION_MODES

  included do
    validate :validate_assignment_distribution_settings
  end

  # The team that takes the conversations of this inbox that arrive with no team
  def default_team
    team_id = auto_assignment_config['default_team_id'].presence
    team_id && account.teams.find_by(id: team_id)
  end

  # Whether a conversation of this inbox (in the given team, or with none) is distributed
  # automatically: by its team's switch, or for one with no team by the inbox's own switch
  # or its default team's
  def distributes_for?(team)
    return team.allow_auto_assign.present? if team

    enable_auto_assignment? || default_team&.allow_auto_assign.present?
  end

  def agent_ids_over_assignment_limit
    return [] if max_assignment_limit.blank?

    # Conversations on hold don't take a slot
    conversations.open
                 .not_on_hold
                 .where.not(assignee_id: nil)
                 .group(:assignee_id)
                 .having(Arel.star.count.gteq(max_assignment_limit))
                 .pluck(:assignee_id)
  end

  private

  def assignment_rules
    auto_assignment_config || {}
  end

  def validate_assignment_distribution_settings
    validate_assignment_rules(:auto_assignment_config)
    team_id = auto_assignment_config['default_team_id'].presence
    return if team_id.blank? || account&.teams&.exists?(id: team_id)

    errors.add(:auto_assignment_config, 'default_team_id is invalid')
  end
end
