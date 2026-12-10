# Distribution settings stored in inbox.auto_assignment_config:
#   max_assignment_limit     - open conversations an agent can hold before auto assignment skips them
#   distribution_mode        - 'round_robin' (default) or 'score' (lowest daily score gets the conversation)
#   response_timeout_minutes - unanswered auto-assigned conversations return to the queue after this time
#   consecutive_assignment_limit - conversations in a row one agent can receive before the next agent gets one
module InboxAssignmentSettings
  extend ActiveSupport::Concern

  DISTRIBUTION_MODES = %w[round_robin score].freeze
  POSITIVE_INTEGER_SETTINGS = %w[max_assignment_limit response_timeout_minutes consecutive_assignment_limit].freeze

  included do
    validate :validate_assignment_distribution_settings
  end

  def max_assignment_limit
    auto_assignment_config['max_assignment_limit'].presence&.to_i
  end

  def response_timeout_minutes
    auto_assignment_config['response_timeout_minutes'].presence&.to_i
  end

  def consecutive_assignment_limit
    auto_assignment_config['consecutive_assignment_limit'].presence&.to_i
  end

  def score_based_distribution?
    auto_assignment_config['distribution_mode'] == 'score'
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

  def validate_assignment_distribution_settings
    POSITIVE_INTEGER_SETTINGS.each do |setting|
      value = auto_assignment_config[setting]
      next if value.blank?
      next if value.to_s.match?(/\A\d+\z/) && value.to_i.positive?

      errors.add(:auto_assignment_config, "#{setting} must be greater than 0")
    end

    distribution_mode = auto_assignment_config['distribution_mode']
    return if distribution_mode.blank? || DISTRIBUTION_MODES.include?(distribution_mode)

    errors.add(:auto_assignment_config, 'distribution_mode is invalid')
  end
end
